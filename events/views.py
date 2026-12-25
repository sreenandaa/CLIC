from django.db import IntegrityError, transaction
from django.db.models import Q
from django.utils import timezone
from rest_framework import serializers, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework_simplejwt.authentication import JWTAuthentication

from accounts.permissions import role_for
from accounts.models import WorkflowSettings

from .models import Event, EventHistory
from .permissions import IsAdminRole, IsApproverOrAdmin, IsChapterHead
from .serializers import EventSerializer

import re
import urllib.request

from django.http import HttpResponse, HttpResponseBadRequest
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny

from .models import Event

FILE_ID_RE = re.compile(r'^[a-zA-Z0-9_-]{10,100}$')
ALLOWED_SIZES = {'w400', 'w800', 'w1600'}
ALLOWED_CONTENT_TYPES = {'image/jpeg', 'image/png', 'image/webp', 'image/gif'}
MAX_IMAGE_BYTES = 5 * 1024 * 1024  # 5 MB limit


@api_view(['GET'])
@permission_classes([AllowAny])
def drive_poster_proxy(request, file_id):
    if not FILE_ID_RE.fullmatch(file_id):
        return HttpResponseBadRequest('Invalid file ID.')

    if not Event.objects.filter(
        status=Event.Status.PUBLISHED,
        poster_url__contains=file_id,
    ).exists():
        return HttpResponse(status=404)

    size = request.GET.get('sz', 'w800')
    if size not in ALLOWED_SIZES:
        size = 'w800'

    drive_url = f'https://google.com{file_id}&sz={size}'
    try:
        req = urllib.request.Request(drive_url, headers={'User-Agent': 'Mozilla/5.0'})
        with urllib.request.urlopen(req, timeout=8) as resp:
            raw_ct = resp.headers.get('Content-Type', '').split(';')[0].strip().lower()
            if raw_ct not in ALLOWED_CONTENT_TYPES:
                return HttpResponse(status=502)

            data = resp.read(MAX_IMAGE_BYTES + 1)
            if len(data) > MAX_IMAGE_BYTES:
                return HttpResponse(status=413)

            response = HttpResponse(data, content_type=raw_ct)
            response['Cache-Control'] = 'public, max-age=86400'
            response['X-Content-Type-Options'] = 'nosniff'
            return response
    except Exception:
        return HttpResponse(status=502)



class ReviewActionSerializer(serializers.Serializer):
    memo = serializers.CharField(required=False, allow_blank=True)


class FeatureActionSerializer(serializers.Serializer):
    featured = serializers.BooleanField()


class EventViewSet(viewsets.ModelViewSet):
    serializer_class = EventSerializer
    authentication_classes = (JWTAuthentication,)

    def get_queryset(self):
        queryset = (
            Event.objects.select_related(
                'chapter',
                'category',
                'venue_ref',
                'created_by__admin_profile',
                'approved_by__admin_profile',
            )
            .prefetch_related('history')
            .order_by('date', 'name')
        )
        user = self.request.user
        role = role_for(user)
        if role in ('APPROVER', 'ADMIN'):
            return queryset
        if role == 'CHAPTER_HEAD':
            return queryset.filter(
                Q(status=Event.Status.PUBLISHED) | Q(created_by=user)
            )
        return queryset.filter(status=Event.Status.PUBLISHED)

    def get_permissions(self):
        permission_classes = {
            'list': (AllowAny,),
            'retrieve': (AllowAny,),
            'metadata': (AllowAny,),
            'create': (IsChapterHead,),
            'update': (IsChapterHead,),
            'partial_update': (IsChapterHead,),
            'destroy': (IsChapterHead,),
            'approve': (IsApproverOrAdmin,),
            'return_for_changes': (IsApproverOrAdmin,),
            'reject': (IsApproverOrAdmin,),
            'publish': (IsAdminRole,),
            'fast_track': (IsAdminRole,),
            'feature': (IsAdminRole,),
        }
        return [
            permission()
            for permission in permission_classes.get(self.action, (IsAdminRole,))
        ]

    def perform_create(self, serializer):
        profile = self.request.user.admin_profile
        event = serializer.save(
            chapter=profile.chapter,
            created_by=self.request.user,
        )
        self._record_history(event, 'Event created')

    def perform_update(self, serializer):
        resubmitting = serializer.instance.status in (
            Event.Status.RETURNED,
            Event.Status.REJECTED,
        )
        event = serializer.save()
        if resubmitting:
            event.status = Event.Status.PENDING
            event.review_memo = ''
            event.save(update_fields=('status', 'review_memo'))
        self._record_history(
            event,
            'Resubmitted event' if resubmitting else 'Event updated',
        )

    def _record_history(self, event, action, memo=''):
        profile = getattr(self.request.user, 'admin_profile', None)
        actor_name = profile.name if profile else self.request.user.get_username()
        EventHistory.objects.create(
            event=event,
            actor=self.request.user,
            actor_name=actor_name,
            action=action,
            memo=memo,
        )

    def _memo(self, request, *, required):
        serializer = ReviewActionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        memo = serializer.validated_data.get('memo', '').strip()
        if required and not memo:
            raise ValidationError({'memo': 'A memo is required for this decision.'})
        return memo

    def _review(self, request, *, action, next_status, memo_required):
        event = self.get_object()
        if event.status not in (Event.Status.PENDING, Event.Status.RETURNED):
            raise ValidationError(
                {'status': 'Only pending or returned events can be reviewed.'}
            )
        memo = self._memo(request, required=memo_required)
        workflow_settings = WorkflowSettings.objects.filter(pk=1).first()
        publish_after_approval = (
            next_status == Event.Status.APPROVED
            and workflow_settings is not None
            and not workflow_settings.require_final_approval
        )
        event.status = (
            Event.Status.PUBLISHED if publish_after_approval else next_status
        )
        event.review_memo = memo
        event.is_approved_tick = next_status == Event.Status.APPROVED
        update_fields = ['status', 'review_memo', 'is_approved_tick']
        if publish_after_approval:
            event.approved_by = request.user
            event.approved_at = timezone.now()
            update_fields.extend(('approved_by', 'approved_at'))
        event.save(update_fields=update_fields)
        history_action = (
            'Approved and published event' if publish_after_approval else action
        )
        self._record_history(event, history_action, memo)
        return Response(self.get_serializer(event).data)

    @action(detail=True, methods=('post',))
    def approve(self, request, pk=None):
        return self._review(
            request,
            action='Approved event',
            next_status=Event.Status.APPROVED,
            memo_required=False,
        )

    @action(detail=True, methods=('post',))
    def return_for_changes(self, request, pk=None):
        return self._review(
            request,
            action='Returned for changes',
            next_status=Event.Status.RETURNED,
            memo_required=True,
        )

    @action(detail=True, methods=('post',))
    def reject(self, request, pk=None):
        return self._review(
            request,
            action='Rejected event',
            next_status=Event.Status.REJECTED,
            memo_required=True,
        )

    def _publish(self, request, event, action):
        event.status = Event.Status.PUBLISHED
        event.is_approved_tick = True
        event.approved_by = request.user
        event.approved_at = timezone.now()
        event.save(
            update_fields=(
                'status',
                'is_approved_tick',
                'approved_by',
                'approved_at',
            )
        )
        self._record_history(event, action)
        return Response(self.get_serializer(event).data)

    @action(detail=True, methods=('post',))
    def publish(self, request, pk=None):
        event = self.get_object()
        if event.status != Event.Status.APPROVED:
            raise ValidationError(
                {'status': 'Only approved events can be published.'}
            )
        return self._publish(request, event, 'Published event')

    @action(detail=True, methods=('post',))
    def fast_track(self, request, pk=None):
        workflow_settings = WorkflowSettings.objects.filter(pk=1).first()
        if workflow_settings is not None and not workflow_settings.allow_fast_track:
            raise ValidationError(
                {'detail': 'Fast-track publishing is disabled by workflow settings.'}
            )
        event = self.get_object()
        if event.status not in (Event.Status.PENDING, Event.Status.RETURNED):
            raise ValidationError(
                {'status': 'Only pending or returned events can be fast-tracked.'}
            )
        return self._publish(request, event, 'Fast-tracked and published')

    @action(detail=True, methods=('post',))
    def feature(self, request, pk=None):
        event = self.get_object()
        if event.status != Event.Status.PUBLISHED:
            raise ValidationError(
                {'status': 'Only published events can be featured.'}
            )
        serializer = FeatureActionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        featured = serializer.validated_data['featured']
        try:
            with transaction.atomic():
                event = Event.objects.select_for_update().get(pk=event.pk)
                if featured:
                    Event.objects.filter(is_featured=True).exclude(
                        pk=event.pk
                    ).update(is_featured=False)
                event.is_featured = featured
                event.save(update_fields=('is_featured',))
        except IntegrityError as error:
            raise ValidationError(
                {'featured': 'Another event was featured at the same time.'}
            ) from error

        self._record_history(
            event,
            'Featured event' if featured else 'Unfeatured event',
        )
        return Response(self.get_serializer(event).data, status=status.HTTP_200_OK)
