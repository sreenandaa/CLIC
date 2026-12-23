from rest_framework import viewsets
from rest_framework_simplejwt.authentication import JWTAuthentication

from .models import Chapter
from .permissions import IsStaffOrReadOnly
from .serializers import ChapterSerializer


class ChapterViewSet(viewsets.ModelViewSet):
    queryset = Chapter.objects.all()
    serializer_class = ChapterSerializer
    permission_classes = (IsStaffOrReadOnly,)
    authentication_classes = (JWTAuthentication,)
