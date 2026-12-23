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
