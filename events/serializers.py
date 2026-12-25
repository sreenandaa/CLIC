import re
from urllib.parse import parse_qs, urlparse

from rest_framework import serializers

from catalog.models import Category, Venue

from .models import Event, EventHistory

DRIVE_ID_RE = re.compile(r'(?:/d/|/file/d/|id=)([a-zA-Z0-9_-]{10,})')


class EventHistorySerializer(serializers.ModelSerializer):
    actor = serializers.CharField(source='actor_name', read_only=True)
    at = serializers.DateTimeField(source='occurred_at', read_only=True)

    class Meta:
        model = EventHistory
        fields = ('actor', 'action', 'at', 'memo')


class EventSerializer(serializers.ModelSerializer):
    title = serializers.CharField(source='name')
    starts_at = serializers.DateTimeField(source='date')
    poster_url = serializers.CharField(required=False, allow_blank=True, allow_null=True)
    poster_preview_url = serializers.ReadOnlyField()
    poster_full_url = serializers.ReadOnlyField()
    category_id = serializers.PrimaryKeyRelatedField(
        source='category',
        queryset=Category.objects.all(),
        allow_null=True,
        required=False,
    )
    category_name = serializers.SerializerMethodField()
    venue_id = serializers.PrimaryKeyRelatedField(
        source='venue_ref',
        queryset=Venue.objects.all(),
        allow_null=True,
        required=False,
    )
    venue_name = serializers.SerializerMethodField()
    chapter_id = serializers.IntegerField(read_only=True)
    chapter_name = serializers.SerializerMethodField()
    host = serializers.SerializerMethodField()
    created_by_id = serializers.IntegerField(read_only=True)
    created_by_name = serializers.SerializerMethodField()
    approved_by_id = serializers.IntegerField(read_only=True)
    approved_by_name = serializers.SerializerMethodField()
    approval_history = EventHistorySerializer(
        source='history',
        many=True,
        read_only=True,
    )

    class Meta:
        model = Event
        fields = (
            'id',
            'title',
            'description',
            'starts_at',
            'ends_at',
            'poster_url',
            'poster_preview_url',
            'poster_full_url',
            'registration_url',
            'registration_deadline',
            'max_participants',
            'status',
            'is_approved_tick',
            'is_featured',
            'chapter_id',
            'chapter_name',
            'created_by_id',
            'created_by_name',
            'approved_by_id',
            'approved_by_name',
            'category_id',
            'category_name',
            'venue_id',
            'venue_name',
            'host',
            'review_memo',
            'created_at',
            'approved_at',
            'approval_history',
        )
        read_only_fields = (
            'id',
            'poster_preview_url',
            'poster_full_url',
            'status',
            'is_approved_tick',
            'is_featured',
            'chapter_id',
            'chapter_name',
            'created_by_id',
            'created_by_name',
            'approved_by_id',
            'approved_by_name',
            'host',
            'review_memo',
            'created_at',
            'approved_at',
            'approval_history',
        )

    def validate_poster_url(self, value):
        if not value:
            return value

        parsed = urlparse(value)
        host = (parsed.netloc or '').lower()

        is_drive_host = (
            host in {'drive.google.com', 'docs.google.com'}
            or (host.endswith('.google.com') and 'drive' in host)
        )
        if is_drive_host:
            if '/folders/' in parsed.path:
                raise serializers.ValidationError(
                    'You pasted a Google Drive folder link. Please open the poster image, '
                    'click Share -> Copy link, and paste the file link.'
                )

            query_id = parse_qs(parsed.query).get('id', [''])[0]
            has_id = bool(
                DRIVE_ID_RE.search(value)
                or re.fullmatch(r'[a-zA-Z0-9_-]{10,}', query_id)
            )
            if not has_id:
                raise serializers.ValidationError(
                    'Invalid Google Drive link. Please click Share -> Copy link on the '
                    'poster image and try again.'
                )

        return value

    def validate(self, attrs):
        if self.instance is None:
            for field in ('category', 'venue_ref', 'ends_at'):
                if attrs.get(field) is None:
                    raise serializers.ValidationError(
                        {field: 'This field is required.'}
                    )

        starts_at = attrs.get('date', getattr(self.instance, 'date', None))
        ends_at = attrs.get(
            'ends_at',
            getattr(self.instance, 'ends_at', None),
        )
        if starts_at is not None and ends_at is not None and ends_at <= starts_at:
            raise serializers.ValidationError(
                {'ends_at': 'The end time must be after the start time.'}
            )
        return attrs

    def create(self, validated_data):
        venue = validated_data.get('venue_ref')
        if venue is not None:
            validated_data['venue'] = venue.venue_name
        return super().create(validated_data)

    def update(self, instance, validated_data):
        venue = validated_data.get('venue_ref')
        if venue is not None:
            validated_data['venue'] = venue.venue_name
        return super().update(instance, validated_data)

    def get_category_name(self, event):
        return event.category.category_name if event.category_id else 'General'

    def get_venue_name(self, event):
        return (
            event.venue_ref.venue_name
            if event.venue_ref_id
            else event.venue
        )

    def get_chapter_name(self, event):
        return event.chapter.chapter_name if event.chapter_id else 'Campus community'

    def get_host(self, event):
        return self.get_chapter_name(event)

    def _user_name(self, user):
        if user is None:
            return None
        profile = getattr(user, 'admin_profile', None)
        return profile.name if profile else user.get_username()

    def get_created_by_name(self, event):
        return self._user_name(event.created_by)

    def get_approved_by_name(self, event):
        return self._user_name(event.approved_by)