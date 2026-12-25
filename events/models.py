import re

from django.conf import settings
from django.db import models
from django.db.models import Q
from django.utils import timezone

from catalog.models import Category, Venue
from chapter.models import Chapter

DRIVE_ID_RE = re.compile(r'(?:/d/|id=)([a-zA-Z0-9_-]{10,})')


class Event(models.Model):

    class Status(models.TextChoices):
        PENDING = 'PENDING', 'Pending review'
        RETURNED = 'RETURNED', 'Changes requested'
        APPROVED = 'APPROVED', 'Approved'
        PUBLISHED = 'PUBLISHED', 'Published'
        REJECTED = 'REJECTED', 'Rejected'

    name = models.CharField(max_length=200)

    description = models.TextField()

    date = models.DateTimeField()

    venue = models.CharField(max_length=200)

    ends_at = models.DateTimeField(null=True, blank=True)

    registration_url = models.URLField(max_length=500, blank=True)

    poster_url = models.URLField(max_length=500, blank=True)

    registration_deadline = models.DateTimeField(null=True, blank=True)

    max_participants = models.PositiveIntegerField(null=True, blank=True)

    status = models.CharField(
        max_length=12,
        choices=Status.choices,
        default=Status.PENDING,
        db_index=True,
    )

    is_approved_tick = models.BooleanField(default=False)

    is_featured = models.BooleanField(default=False)

    review_memo = models.TextField(blank=True)

    chapter = models.ForeignKey(
        Chapter,
        on_delete=models.PROTECT,
        related_name='events',
        null=True,
        blank=True,
    )

    category = models.ForeignKey(
        Category,
        on_delete=models.PROTECT,
        related_name='events',
        null=True,
        blank=True,
    )

    venue_ref = models.ForeignKey(
        Venue,
        on_delete=models.PROTECT,
        related_name='events',
        null=True,
        blank=True,
    )

    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        related_name='created_events',
        null=True,
        blank=True,
    )

    approved_by = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        related_name='approved_events',
        null=True,
        blank=True,
    )

    created_at = models.DateTimeField(default=timezone.now, editable=False)

    approved_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ['date', 'name']
        constraints = [
            models.UniqueConstraint(
                fields=['is_featured'],
                condition=Q(is_featured=True),
                name='events_only_one_featured',
            ),
        ]

    def __str__(self):
        return self.name

    @property
    def drive_file_id(self):
        if not self.poster_url or 'drive.google.com' not in self.poster_url:
            return None
        match = DRIVE_ID_RE.search(self.poster_url)
        return match.group(1) if match else None

    @property
    def poster_preview_url(self):
        if self.drive_file_id:
            return f'https://lh3.googleusercontent.com/d/{self.drive_file_id}=w400'
        return self.poster_url or None

    @property
    def poster_full_url(self):
        if self.drive_file_id:
            return f'https://lh3.googleusercontent.com/d/{self.drive_file_id}=w1600'
        return self.poster_url or None

class EventHistory(models.Model):
    event = models.ForeignKey(
        Event,
        on_delete=models.CASCADE,
        related_name='history',
    )
    actor = models.ForeignKey(
        settings.AUTH_USER_MODEL,
        on_delete=models.SET_NULL,
        null=True,
        blank=True,
        related_name='event_history_entries',
    )
    actor_name = models.CharField(max_length=150)
    action = models.CharField(max_length=100)
    memo = models.TextField(blank=True)
    occurred_at = models.DateTimeField(auto_now_add=True)

    class Meta:
        ordering = ['occurred_at', 'pk']

    def __str__(self):
        return '{}: {}'.format(self.event, self.action)
