from rest_framework import serializers, viewsets
from rest_framework import status
from rest_framework.permissions import IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView
from rest_framework_simplejwt.authentication import JWTAuthentication
from rest_framework_simplejwt.views import TokenObtainPairView
from rest_framework_simplejwt.serializers import TokenBlacklistSerializer

from .models import AccessLog, AdminUser, WorkflowSettings
from .permissions import IsAdminRole, role_for
from .serializers import (
    AccessLogSerializer,
    AdminUserSerializer,
    EmailTokenObtainPairSerializer,
)


class AdminUserViewSet(viewsets.ModelViewSet):
    queryset = AdminUser.objects.select_related('user', 'chapter')
    serializer_class = AdminUserSerializer
    permission_classes = (IsAdminRole,)
    authentication_classes = (JWTAuthentication,)

    def perform_destroy(self, instance):
        instance.user.delete()


class EmailTokenObtainPairView(TokenObtainPairView):
    serializer_class = EmailTokenObtainPairSerializer


class CurrentAdminUserView(APIView):
    authentication_classes = (JWTAuthentication,)
    permission_classes = (IsAuthenticated,)

    def get(self, request):
        role = role_for(request.user)
        if role is None:
            return Response(
                {'detail': 'This account does not have staff access.'},
                status=status.HTTP_403_FORBIDDEN,
            )

        profile = getattr(request.user, 'admin_profile', None)
        return Response(
            {
                'user_id': request.user.pk,
                'name': profile.name if profile else request.user.get_username(),
                'email': request.user.email,
                'role': role,
                'chapter_id': profile.chapter_id if profile else None,
                'chapter_name': (
                    profile.chapter.chapter_name
                    if profile is not None and profile.chapter_id
                    else None
                ),
            }
        )


class LogoutView(APIView):
    authentication_classes = (JWTAuthentication,)
    permission_classes = (IsAuthenticated,)

    def post(self, request):
        serializer = TokenBlacklistSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        profile = getattr(request.user, 'admin_profile', None)
        AccessLog.objects.create(
            user=request.user,
            actor_name=profile.name if profile else request.user.get_username(),
            action='Logged out',
            ip_address=request.META.get('REMOTE_ADDR'),
        )
        return Response(status=status.HTTP_204_NO_CONTENT)


class AccessLogViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = AccessLog.objects.select_related('user')
    serializer_class = AccessLogSerializer
    permission_classes = (IsAdminRole,)
    authentication_classes = (JWTAuthentication,)


class WorkflowSettingsSerializer(serializers.ModelSerializer):
    class Meta:
        model = WorkflowSettings
        fields = ('require_final_approval', 'allow_fast_track', 'updated_at')
        read_only_fields = ('updated_at',)


class WorkflowSettingsView(APIView):
    authentication_classes = (JWTAuthentication,)
    permission_classes = (IsAdminRole,)

    def get(self, request):
        settings, _ = WorkflowSettings.objects.get_or_create(pk=1)
        return Response(WorkflowSettingsSerializer(settings).data)

    def patch(self, request):
        settings, _ = WorkflowSettings.objects.get_or_create(pk=1)
        serializer = WorkflowSettingsSerializer(
            settings,
            data=request.data,
            partial=True,
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(serializer.data)
