from django.contrib.auth import get_user_model
from rest_framework import status
from rest_framework.test import APITestCase

from .models import Chapter


class ChapterApiTests(APITestCase):
    def test_chapters_can_be_listed_without_authentication(self):
        Chapter.objects.create(chapter_name='IEEE')

        response = self.client.get('/api/chapters/')

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertEqual(response.data[0]['chapter_name'], 'IEEE')

    def test_anonymous_user_cannot_create_chapter(self):
        response = self.client.post(
            '/api/chapters/',
            {'chapter_name': 'IEEE'},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)
        self.assertFalse(Chapter.objects.exists())

    def test_staff_user_can_create_update_and_delete_chapter(self):
        staff_user = get_user_model().objects.create_user(
            username='chapter-admin',
            password='test-password',
            is_staff=True,
        )
        self.client.force_authenticate(user=staff_user)

        create_response = self.client.post(
            '/api/chapters/',
            {'chapter_name': 'IEEE'},
            format='json',
        )
        self.assertEqual(create_response.status_code, status.HTTP_201_CREATED)
        chapter_id = create_response.data['chapter_id']

        update_response = self.client.patch(
            '/api/chapters/{}/'.format(chapter_id),
            {'chapter_name': 'IEEE TKMCE'},
            format='json',
        )
        self.assertEqual(update_response.status_code, status.HTTP_200_OK)
        self.assertEqual(update_response.data['chapter_name'], 'IEEE TKMCE')

        delete_response = self.client.delete(
            '/api/chapters/{}/'.format(chapter_id),
        )
        self.assertEqual(delete_response.status_code, status.HTTP_204_NO_CONTENT)
        self.assertFalse(Chapter.objects.exists())
