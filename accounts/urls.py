from django.urls import path
from rest_framework.routers import SimpleRouter

from .views import (
    AccessLogViewSet,
    AdminUserViewSet,
    CurrentAdminUserView,
    EmailTokenObtainPairView,
    LogoutView,
    WorkflowSettingsView,
)

router = SimpleRouter()
router.register('admin-users', AdminUserViewSet, basename='admin-user')
router.register('access-logs', AccessLogViewSet, basename='access-log')

urlpatterns = [
    path('token/', EmailTokenObtainPairView.as_view(), name='token_obtain_pair'),
    path('me/', CurrentAdminUserView.as_view(), name='current_admin_user'),
    path('logout/', LogoutView.as_view(), name='logout'),
    path(
        'workflow-settings/',
        WorkflowSettingsView.as_view(),
        name='workflow_settings',
    ),
] + router.urls
