from django.contrib.auth import get_user_model
from rest_framework import status
from rest_framework.test import APITestCase

from .models import Category, Venue


class CatalogApiTests(APITestCase):
    def test_categories_and_venues_are_publicly_readable(self):
        Category.objects.create(category_name='Academic')
        Venue.objects.create(venue_name='Main Auditorium')

        category_response = self.client.get('/api/categories/')
        venue_response = self.client.get('/api/venues/')

        self.assertEqual(category_response.status_code, status.HTTP_200_OK)
        self.assertEqual(venue_response.status_code, status.HTTP_200_OK)
        self.assertEqual(
            category_response.data[0]['category_name'],
            'Academic',
        )
        self.assertEqual(
            venue_response.data[0]['venue_name'],
            'Main Auditorium',
        )

    def test_anonymous_user_cannot_create_catalog_entries(self):
        category_response = self.client.post(
            '/api/categories/',
            {'category_name': 'Academic'},
            format='json',
        )
        venue_response = self.client.post(
            '/api/venues/',
            {'venue_name': 'Main Auditorium'},
            format='json',
        )

        self.assertEqual(
            category_response.status_code,
            status.HTTP_401_UNAUTHORIZED,
        )
        self.assertEqual(
            venue_response.status_code,
            status.HTTP_401_UNAUTHORIZED,
        )
        self.assertFalse(Category.objects.exists())
        self.assertFalse(Venue.objects.exists())

    def test_admin_can_create_catalog_entries(self):
        admin = get_user_model().objects.create_superuser(
            username='root',
            email='root@example.com',
            password='test-password-123',
        )
        self.client.force_authenticate(user=admin)

        category_response = self.client.post(
            '/api/categories/',
            {'category_name': 'Academic'},
            format='json',
        )
        venue_response = self.client.post(
            '/api/venues/',
            {'venue_name': 'Main Auditorium'},
            format='json',
        )

        self.assertEqual(
            category_response.status_code,
            status.HTTP_201_CREATED,
        )
        self.assertEqual(venue_response.status_code, status.HTTP_201_CREATED)
