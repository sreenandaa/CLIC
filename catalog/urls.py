from rest_framework.routers import SimpleRouter

from .views import CategoryViewSet, VenueViewSet

router = SimpleRouter()
router.register('categories', CategoryViewSet, basename='category')
router.register('venues', VenueViewSet, basename='venue')

urlpatterns = router.urls
