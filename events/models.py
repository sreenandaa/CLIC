from django.db import models

class Event(models.Model):

    name = models.CharField(max_length=200)

    description = models.TextField()

    date = models.DateTimeField()

    venue = models.CharField(max_length=200)

    registration_deadline = models.DateTimeField()

    max_participants = models.PositiveIntegerField()

    def __str__(self):
        return self.name  
    # this function returns the name of the event when we print an instance of the Event model.