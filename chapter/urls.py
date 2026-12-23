from rest_framework.routers import SimpleRouter

from .views import ChapterViewSet

router = SimpleRouter()
router.register('chapters', ChapterViewSet, basename='chapter')

urlpatterns = router.urls
