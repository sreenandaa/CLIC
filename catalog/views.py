from rest_framework import viewsets
from rest_framework_simplejwt.authentication import JWTAuthentication

from accounts.permissions import IsAdminRoleOrReadOnly
from .models import Category, Venue
from .serializers import CategorySerializer, VenueSerializer


class CategoryViewSet(viewsets.ModelViewSet):
    queryset = Category.objects.all()
    serializer_class = CategorySerializer
    permission_classes = (IsAdminRoleOrReadOnly,)
    authentication_classes = (JWTAuthentication,)


class VenueViewSet(viewsets.ModelViewSet):
    queryset = Venue.objects.all()
    serializer_class = VenueSerializer
    permission_classes = (IsAdminRoleOrReadOnly,)
    authentication_classes = (JWTAuthentication,)
