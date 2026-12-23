from django.contrib import admin

from .models import AdminUser


@admin.register(AdminUser)
class AdminUserAdmin(admin.ModelAdmin):
    list_display = ('user_id', 'name', 'email', 'role', 'chapter')
    list_filter = ('role', 'chapter')
    search_fields = ('name', 'user__email', 'contact_number')

    @admin.display(ordering='user__email', description='Email')
    def email(self, obj):
        return obj.user.email
