from django.db import migrations, models


class Migration(migrations.Migration):

    initial = True

    dependencies = []

    operations = [
        migrations.CreateModel(
            name='Chapter',
            fields=[
                ('chapter_id', models.BigAutoField(primary_key=True, serialize=False)),
                ('chapter_name', models.CharField(max_length=150, unique=True)),
            ],
            options={
                'ordering': ['chapter_name'],
            },
        ),
    ]
