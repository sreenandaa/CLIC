from rest_framework.permissions import SAFE_METHODS, BasePermission


def role_for(user):
    if not user or not user.is_authenticated:
        return None
    if user.is_superuser or user.is_staff:
        return 'ADMIN'
    profile = getattr(user, 'admin_profile', None)
    return profile.role if profile else None


class IsAdminRole(BasePermission):
    def has_permission(self, request, view):
        return role_for(request.user) == 'ADMIN'


class IsAdminRoleOrReadOnly(BasePermission):
    def has_permission(self, request, view):
        return request.method in SAFE_METHODS or role_for(request.user) == 'ADMIN'


class IsChapterHead(BasePermission):
    def has_permission(self, request, view):
        profile = getattr(request.user, 'admin_profile', None)
        return (
            role_for(request.user) == 'CHAPTER_HEAD'
            and profile is not None
            and profile.chapter_id is not None
        )

    def has_object_permission(self, request, view, obj):
        profile = request.user.admin_profile
        return (
            obj.chapter_id == profile.chapter_id
            and obj.status == 'PENDING'
        )


class IsApproverOrAdmin(BasePermission):
    def has_permission(self, request, view):
        return role_for(request.user) in ('APPROVER', 'ADMIN')
