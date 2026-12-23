from django.db import models


class Category(models.Model):
    category_id = models.BigAutoField(primary_key=True)
    category_name = models.CharField(max_length=100, unique=True)

    class Meta:
        ordering = ['category_name']
        verbose_name_plural = 'categories'

    def __str__(self):
        return self.category_name


class Venue(models.Model):
    venue_id = models.BigAutoField(primary_key=True)
    venue_name = models.CharField(max_length=150, unique=True)

    class Meta:
        ordering = ['venue_name']

    def __str__(self):
        return self.venue_name
