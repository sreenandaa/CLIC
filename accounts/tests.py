from django.contrib.auth import get_user_model
from rest_framework import status
from rest_framework.test import APITestCase

from chapter.models import Chapter
from .models import AccessLog, AdminUser, WorkflowSettings


class AccountApiTests(APITestCase):
    def test_login_profile_and_logout_are_recorded_with_client_ip(self):
        user = get_user_model().objects.create_user(
            username='head@example.com',
            email='head@example.com',
            password='test-password-123',
        )
        chapter = Chapter.objects.create(chapter_name='IEEE')
        AdminUser.objects.create(
            user=user,
            name='Chapter Head',
            role=AdminUser.Role.CHAPTER_HEAD,
            chapter=chapter,
        )

        token_response = self.client.post(
            '/api/token/',
            {'email': 'head@example.com', 'password': 'test-password-123'},
            format='json',
        )
        self.assertEqual(token_response.status_code, status.HTTP_200_OK)
        self.assertEqual(AccessLog.objects.get().action, 'Logged in')

        self.client.credentials(
            HTTP_AUTHORIZATION='Bearer ' + token_response.data['access']
        )
        profile_response = self.client.get('/api/me/')
        self.assertEqual(profile_response.status_code, status.HTTP_200_OK)
        self.assertEqual(profile_response.data['role'], 'CHAPTER_HEAD')
        self.assertEqual(profile_response.data['chapter_name'], 'IEEE')

        logout_response = self.client.post(
            '/api/logout/',
            {'refresh': token_response.data['refresh']},
            format='json',
        )
        self.assertEqual(logout_response.status_code, status.HTTP_204_NO_CONTENT)
        self.assertEqual(
            list(AccessLog.objects.order_by('action').values_list('action', flat=True)),
            ['Logged in', 'Logged out'],
        )
        self.assertEqual(
            AccessLog.objects.get(action='Logged in').ip_address,
            '127.0.0.1',
        )

    def test_account_without_staff_profile_cannot_obtain_a_staff_token(self):
        get_user_model().objects.create_user(
            username='student@example.com',
            email='student@example.com',
            password='test-password-123',
        )

        response = self.client.post(
            '/api/token/',
            {'email': 'student@example.com', 'password': 'test-password-123'},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_401_UNAUTHORIZED)
        self.assertFalse(AccessLog.objects.exists())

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

    def test_admin_can_update_workflow_settings(self):
        admin = get_user_model().objects.create_superuser(
            username='root',
            email='root@example.com',
            password='test-password-123',
        )
        self.client.force_authenticate(user=admin)

        response = self.client.patch(
            '/api/workflow-settings/',
            {
                'require_final_approval': False,
                'allow_fast_track': False,
            },
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_200_OK)
        settings = WorkflowSettings.objects.get(pk=1)
        self.assertFalse(settings.require_final_approval)
        self.assertFalse(settings.allow_fast_track)

    def test_non_admin_cannot_update_workflow_settings(self):
        user = get_user_model().objects.create_user(
            username='approver@example.com',
            email='approver@example.com',
            password='test-password-123',
        )
        AdminUser.objects.create(
            user=user,
            name='Approver',
            role=AdminUser.Role.APPROVER,
        )
        self.client.force_authenticate(user=user)

        response = self.client.patch(
            '/api/workflow-settings/',
            {'require_final_approval': False},
            format='json',
        )

        self.assertEqual(response.status_code, status.HTTP_403_FORBIDDEN)
