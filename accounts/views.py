from rest_framework import viewsets
from rest_framework_simplejwt.authentication import JWTAuthentication
from rest_framework_simplejwt.views import TokenObtainPairView

from .models import AdminUser
from .permissions import IsAdminRole
from .serializers import AdminUserSerializer, EmailTokenObtainPairSerializer


class AdminUserViewSet(viewsets.ModelViewSet):
    queryset = AdminUser.objects.select_related('user', 'chapter')
    serializer_class = AdminUserSerializer
    permission_classes = (IsAdminRole,)
    authentication_classes = (JWTAuthentication,)

    def perform_destroy(self, instance):
        instance.user.delete()


class EmailTokenObtainPairView(TokenObtainPairView):
    serializer_class = EmailTokenObtainPairSerializer
