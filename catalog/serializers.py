from rest_framework import serializers

from .models import Category, Venue


class CategorySerializer(serializers.ModelSerializer):
    class Meta:
        model = Category
        fields = ('category_id', 'category_name')
        read_only_fields = ('category_id',)


class VenueSerializer(serializers.ModelSerializer):
    class Meta:
        model = Venue
        fields = ('venue_id', 'venue_name')
        read_only_fields = ('venue_id',)
