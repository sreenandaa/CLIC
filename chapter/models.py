from django.db import models


class Chapter(models.Model):
    chapter_id = models.BigAutoField(primary_key=True)
    chapter_name = models.CharField(max_length=150, unique=True)

    class Meta:
        ordering = ['chapter_name']

    def __str__(self):
        return self.chapter_name
