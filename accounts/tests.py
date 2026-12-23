from django.contrib.auth import get_user_model
from rest_framework import status
from rest_framework.test import APITestCase

from chapter.models import Chapter
from .models import AdminUser


class AccountApiTests(APITestCase):
    def test_admin_can_obtain_jwt_with_email_and_access_protected_api(self):
        user = get_user_model().objects.create_user(
            username='head@example.com',
            email='head@example.com',
            password='test-password-123',
        )
        AdminUser.objects.create(
            user=user,
            name='Application Admin',
            role=AdminUser.Role.ADMIN,
        )

        response = self.client.post(
            '/api/token/',
            {'email': 'head@example.com', 'password': 'test-password-123'},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        self.assertIn('access', response.data)
        self.assertIn('refresh', response.data)

        self.client.credentials(
            HTTP_AUTHORIZATION='Bearer ' + response.data['access']
        )
        protected_response = self.client.get('/api/admin-users/')

        self.assertEqual(
            protected_response.status_code,
            status.HTTP_200_OK,
        )
        self.assertEqual(protected_response.data[0]['email'], 'head@example.com')

    def test_non_admin_cannot_manage_user_profiles(self):
        response = self.client.get('/api/admin-users/')

        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)

    def test_admin_can_create_chapter_head_profile(self):
        admin = get_user_model().objects.create_superuser(
            username='root',
            email='root@example.com',
            password='test-password-123',
        )
        chapter = Chapter.objects.create(chapter_name='IEEE')
        self.client.force_authenticate(user=admin)

        response = self.client.post(
            '/api/admin-users/',
            {
                'name': 'Chapter Head',
                'email': 'head@example.com',
                'password': 'test-password-123',
                'contact_number': '1234567890',
                'role': AdminUser.Role.CHAPTER_HEAD,
                'chapter': chapter.chapter_id,
            },
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_201_CREATED)
        self.assertEqual(response.data['chapter'], chapter.chapter_id)
        self.assertNotIn('password', response.data)

    def test_deleting_profile_also_deactivates_its_login_account(self):
        admin = get_user_model().objects.create_superuser(
            username='root',
            email='root@example.com',
            password='test-password-123',
        )
        chapter = Chapter.objects.create(chapter_name='IEEE')
        chapter_head = get_user_model().objects.create_user(
            username='head@example.com',
            email='head@example.com',
            password='test-password-123',
        )
        AdminUser.objects.create(
            user=chapter_head,
            name='Chapter Head',
            role=AdminUser.Role.CHAPTER_HEAD,
            chapter=chapter,
        )
        self.client.force_authenticate(user=admin)

        response = self.client.delete(
            '/api/admin-users/{}/'.format(chapter_head.pk),
        )

        self.assertEqual(response.status_code, status.HTTP_204_NO_CONTENT)
        self.assertFalse(
            get_user_model().objects.filter(pk=chapter_head.pk).exists()
        )
