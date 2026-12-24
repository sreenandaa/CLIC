from django.conf import settings
from django.db import models

from chapter.models import Chapter


class AdminUser(models.Model):
    class Role(models.TextChoices):
        CHAPTER_HEAD = 'CHAPTER_HEAD', 'Chapter Head'
        APPROVER = 'APPROVER', 'Approver'
        ADMIN = 'ADMIN', 'Admin'

    user = models.OneToOneField(
        settings.AUTH_USER_MODEL,
        on_delete=models.CASCADE,
        primary_key=True,
        related_name='admin_profile',
    )
    name = models.CharField(max_length=150)
    contact_number = models.CharField(max_length=30, blank=True)
    role = models.CharField(max_length=20, choices=Role.choices)
    chapter = models.ForeignKey(
        Chapter,
        on_delete=models.PROTECT,
        related_name='admin_users',
        null=True,
        blank=True,
    )

    class Meta:
        ordering = ['name']

    def __str__(self):
        return self.name


class AccessLog(models.Model):
    user = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='access_logs',
    )
    actor_name = models.CharField(max_length=150)
    action = models.CharField(max_length=40)
    ip_address = models.GenericIPAddressField(null=True, blank=True)
    occurred_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['-occurred_at', '-pk']

    def __str__(self):
        return '{} {} {}'.format(self.actor_name, self.action, self.occurred_at)


class WorkflowSettings(models.Model):
    id = models.PositiveSmallIntegerField(primary_key=True, default=1, editable=False)
    require_final_approval = models.BooleanField(default=True)
    allow_fast_track = models.BooleanField(default=True)
    updated_at = models.DateTimeField(auto_now=True)

    def save(self, *args, **kwargs):
        self.pk = 1
        super().save(*args, **kwargs)
