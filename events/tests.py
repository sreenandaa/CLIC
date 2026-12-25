from datetime import timedelta

from django.contrib.auth import get_user_model
from django.utils import timezone
from rest_framework import status
from rest_framework.test import APITestCase

from accounts.models import AdminUser, WorkflowSettings
from catalog.models import Category, Venue
from chapter.models import Chapter
from .models import Event, EventHistory


class EventApiTests(APITestCase):
    def setUp(self):
        self.chapter = Chapter.objects.create(chapter_name='IEEE')
        self.category = Category.objects.create(category_name='Academic')
        self.venue = Venue.objects.create(venue_name='Main Auditorium')
        self.chapter_head = self._staff_user(
            'head@example.com',
            AdminUser.Role.CHAPTER_HEAD,
            self.chapter,
        )
        self.approver = self._staff_user(
            'approver@example.com',
            AdminUser.Role.APPROVER,
        )
        self.admin = self._staff_user(
            'admin@example.com',
            AdminUser.Role.ADMIN,
        )

    def _staff_user(self, email, role, chapter=None):
        user = get_user_model().objects.create_user(
            username=email,
            email=email,
            password='test-password-123',
        )
        AdminUser.objects.create(
            user=user,
            name=email.split('@')[0].title(),
            role=role,
            chapter=chapter,
        )
        return user

    def _event(self, *, status_value=Event.Status.PENDING, chapter=None):
        starts_at = timezone.now() + timedelta(days=1)
        return Event.objects.create(
            name='Research seminar',
            description='A campus seminar.',
            date=starts_at,
            ends_at=starts_at + timedelta(hours=2),
            venue=self.venue.venue_name,
            venue_ref=self.venue,
            category=self.category,
            chapter=chapter or self.chapter,
            status=status_value,
        )

    def _event_payload(self):
        starts_at = timezone.now() + timedelta(days=2)
        return {
            'title': 'New campus seminar',
            'description': 'A new seminar.',
            'starts_at': starts_at.isoformat(),
            'ends_at': (starts_at + timedelta(hours=2)).isoformat(),
            'category_id': self.category.pk,
            'venue_id': self.venue.pk,
            'poster_url': 'https://example.org',
            'registration_url': 'https://example.org',
        }

    def test_public_feed_contains_only_published_events(self):
        published = self._event(status_value=Event.Status.PUBLISHED)
        self._event(status_value=Event.Status.PENDING)

        response = self.client.get('/api/events/')

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual([item['id'] for item in response.data], [published.pk])
        self.assertEqual(response.data[0]['category_name'], 'Academic')
        self.assertEqual(response.data[0]['venue_name'], 'Main Auditorium')

    def test_chapter_head_creates_an_owned_pending_event(self):
        self.client.force_authenticate(user=self.chapter_head)

        response = self.client.post(
            '/api/events/',
            self._event_payload(),
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        event = Event.objects.get(pk=response.data['id'])
        self.assertEqual(event.created_by, self.chapter_head)
        self.assertEqual(event.chapter, self.chapter)
        self.assertEqual(event.status, Event.Status.PENDING)
        self.assertEqual(event.venue, 'Main Auditorium')
        self.assertEqual(event.history.get().action, 'Event created')
        self.assertEqual(
            response.data['poster_preview_url'],
            'https://example.org',
        )
        self.assertEqual(
            response.data['poster_full_url'],
            'https://example.org',
        )

    def test_google_drive_poster_url_generates_preview_and_full_urls(self):
        self.client.force_authenticate(user=self.chapter_head)
        file_id = '1AbCdEfGhIjKlMnOpQrStUvWxYz'
        payload = self._event_payload()
        payload['poster_url'] = (
            f'https://drive.google.com/file/d/{file_id}/view?usp=sharing'
        )

        response = self.client.post('/api/events/', payload, format='json')

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(
            response.data['poster_preview_url'],
            f'https://google.com{file_id}&sz=w400',
        )
        self.assertEqual(
            response.data['poster_full_url'],
            f'https://google.com{file_id}&sz=w1600',
        )


    def test_google_drive_folder_or_invalid_link_is_rejected(self):
        self.client.force_authenticate(user=self.chapter_head)

        folder_payload = self._event_payload()
        folder_payload['poster_url'] = (
            'https://drive.google.com/drive/folders/1AbCdEfGhIjKlMnOpQrStUvWxYz'
        )
        folder_response = self.client.post(
            '/api/events/',
            folder_payload,
            format='json',
        )
        self.assertEqual(folder_response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('poster_url', folder_response.data)

        invalid_payload = self._event_payload()
        invalid_payload['poster_url'] = 'https://drive.google.com/open'
        invalid_response = self.client.post(
            '/api/events/',
            invalid_payload,
            format='json',
        )
        self.assertEqual(invalid_response.status_code, status.HTTP_400_BAD_REQUEST)
        self.assertIn('poster_url', invalid_response.data)

    def test_anonymous_and_approver_cannot_create_events(self):
        payload = self._event_payload()
        self.assertEqual(
            self.client.post('/api/events/', payload, format='json').status_code,
            status.HTTP_401_UNAUTHORIZED,
        )

        self.client.force_authenticate(user=self.approver)
        response = self.client.post('/api/events/', payload, format='json')
        self.assertEqual(response.status_code, status.HTTP_403_FORBIDDEN)

    def test_chapter_head_cannot_edit_another_chapter_event(self):
        other_chapter = Chapter.objects.create(chapter_name='SAE TKMCE')
        event = self._event(chapter=other_chapter)
        self.client.force_authenticate(user=self.chapter_head)

        response = self.client.patch(
            '/api/events/{}/'.format(event.pk),
            {'title': 'Unauthorized edit'},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_404_NOT_FOUND)
        event.refresh_from_db()
        self.assertEqual(event.name, 'Research seminar')

    def test_approver_can_return_event_with_memo_then_chapter_head_can_edit(self):
        event = self._event()
        event.created_by = self.chapter_head
        event.save(update_fields=('created_by',))
        self.client.force_authenticate(user=self.approver)
        review_response = self.client.post(
            '/api/events/{}/return_for_changes/'.format(event.pk),
            {'memo': 'Please confirm the venue booking.'},
            format='json',
        )
        self.assertEqual(review_response.status_code, status.HTTP_200_OK)
        event.refresh_from_db()
        self.assertEqual(event.status, Event.Status.RETURNED)
        self.assertEqual(event.review_memo, 'Please confirm the venue booking.')

        self.client.force_authenticate(user=self.chapter_head)
        update_response = self.client.patch(
            '/api/events/{}/'.format(event.pk),
            {'title': 'Updated seminar'},
            format='json',
        )
        self.assertEqual(update_response.status_code, status.HTTP_200_OK)
        event.refresh_from_db()
        self.assertEqual(event.name, 'Updated seminar')
        self.assertEqual(event.status, Event.Status.PENDING)
        self.assertEqual(event.review_memo, '')
        self.assertEqual(
            list(
                EventHistory.objects.filter(event=event).values_list(
                    'action',
                    flat=True,
                )
            ),
            ['Returned for changes', 'Resubmitted event'],
        )

    def test_chapter_head_can_resubmit_a_rejected_event(self):
        event = self._event(status_value=Event.Status.REJECTED)
        event.created_by = self.chapter_head
        event.review_memo = 'Please correct the event details.'
        event.save(update_fields=('created_by', 'review_memo'))
        self.client.force_authenticate(user=self.chapter_head)

        response = self.client.patch(
            '/api/events/{}/'.format(event.pk),
            {'title': 'Corrected seminar'},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        event.refresh_from_db()
        self.assertEqual(event.name, 'Corrected seminar')
        self.assertEqual(event.status, Event.Status.PENDING)
        self.assertEqual(event.review_memo, '')
        self.assertEqual(
            event.history.order_by('-occurred_at').first().action,
            'Resubmitted event',
        )

    def test_approver_and_admin_publish_and_featured_event_is_unique(self):
        first = self._event()
        second = self._event()
        self.client.force_authenticate(user=self.approver)
        approve_response = self.client.post(
            '/api/events/{}/approve/'.format(first.pk),
            {},
            format='json',
        )
        self.assertEqual(approve_response.status_code, status.HTTP_200_OK)
        first.refresh_from_db()
        self.assertTrue(first.is_approved_tick)
        self.assertEqual(first.status, Event.Status.APPROVED)

        self.client.force_authenticate(user=self.admin)
        publish_response = self.client.post(
            '/api/events/{}/publish/'.format(first.pk),
            {},
            format='json',
        )
        self.assertEqual(publish_response.status_code, status.HTTP_200_OK)
        feature_response = self.client.post(
            '/api/events/{}/feature/'.format(first.pk),
            {'featured': True},
            format='json',
        )
        self.assertEqual(feature_response.status_code, status.HTTP_200_OK)
        second.status = Event.Status.PUBLISHED
        second.save(update_fields=('status',))
        self.client.post(
            '/api/events/{}/feature/'.format(second.pk),
            {'featured': True},
            format='json',
        )
        first.refresh_from_db()
        second.refresh_from_db()
        self.assertFalse(first.is_featured)
        self.assertTrue(second.is_featured)

    def test_reject_requires_a_memo(self):
        event = self._event()
        self.client.force_authenticate(user=self.approver)
        response = self.client.post(
            '/api/events/{}/reject/'.format(event.pk),
            {'memo': '  '},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_400_BAD_REQUEST)
        event.refresh_from_db()
        self.assertEqual(event.status, Event.Status.PENDING)

    def test_workflow_setting_can_publish_on_approval_and_disable_fast_track(self):
        WorkflowSettings.objects.create(
            require_final_approval=False,
            allow_fast_track=False,
        )
        event = self._event()
        self.client.force_authenticate(user=self.approver)
        response = self.client.post(
            '/api/events/{}/approve/'.format(event.pk),
            {},
            format='json',
        )
        self.assertEqual(response.status_code, status.HTTP_200_OK)
        event.refresh_from_db()
        self.assertEqual(event.status, Event.Status.PUBLISHED)
        self.assertEqual(event.approved_by, self.approver)
        self.assertEqual(event.history.get().action, 'Approved and published event')
        another_event = self._event()
        self.client.force_authenticate(user=self.admin)
        fast_track_response = self.client.post(
            '/api/events/{}/fast_track/'.format(another_event.pk),
            {},
            format='json',
        )
        self.assertEqual(
            fast_track_response.status_code,
            status.HTTP_400_BAD_REQUEST,
        )
        another_event.refresh_from_db()
        self.assertEqual(another_event.status, Event.Status.PENDING)