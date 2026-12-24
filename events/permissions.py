from rest_framework.permissions import BasePermission

from accounts.permissions import role_for


class IsChapterHead(BasePermission):
    def has_permission(self, request, view):
        profile = getattr(request.user, 'admin_profile', None)
        return (
            role_for(request.user) == 'CHAPTER_HEAD'
            and profile is not None
            and profile.chapter_id is not None
        )

    def has_object_permission(self, request, view, obj):
        return (
            obj.created_by_id == request.user.pk
            and obj.status in ('PENDING', 'RETURNED', 'REJECTED')
        )


class IsApproverOrAdmin(BasePermission):
    def has_permission(self, request, view):
        return role_for(request.user) in ('APPROVER', 'ADMIN')


class IsAdminRole(BasePermission):
    def has_permission(self, request, view):
        return role_for(request.user) == 'ADMIN'
