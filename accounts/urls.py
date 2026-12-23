from django.urls import path
from rest_framework.routers import SimpleRouter

from .views import AdminUserViewSet, EmailTokenObtainPairView

router = SimpleRouter()
router.register('admin-users', AdminUserViewSet, basename='admin-user')

urlpatterns = [
    path('token/', EmailTokenObtainPairView.as_view(), name='token_obtain_pair'),
] + router.urls
