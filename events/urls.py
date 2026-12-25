from django.urls import path, include
from rest_framework.routers import DefaultRouter
from .views import EventViewSet, drive_poster_proxy


router = DefaultRouter()

router.register('events', EventViewSet, basename='event')

urlpatterns = [
    path('poster-proxy/<str:file_id>/', drive_poster_proxy, name='drive-poster-proxy'),
    path('', include(router.urls)),
]