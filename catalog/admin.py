from django.contrib import admin

from .models import Category, Venue


@admin.register(Category)
class CategoryAdmin(admin.ModelAdmin):
    list_display = ('category_id', 'category_name')
    search_fields = ('category_name',)


@admin.register(Venue)
class VenueAdmin(admin.ModelAdmin):
    list_display = ('venue_id', 'venue_name')
    search_fields = ('venue_name',)
