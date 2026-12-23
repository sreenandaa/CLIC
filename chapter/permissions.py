from rest_framework.permissions import SAFE_METHODS, BasePermission

from accounts.permissions import IsAdminRoleOrReadOnly


class IsStaffOrReadOnly(IsAdminRoleOrReadOnly):
    pass
