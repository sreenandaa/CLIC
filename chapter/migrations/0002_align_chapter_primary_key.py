from django.db import migrations


def align_chapter_primary_key(apps, schema_editor):
    chapter_model = apps.get_model('chapter', 'Chapter')
    table_name = chapter_model._meta.db_table
    with schema_editor.connection.cursor() as cursor:
        if table_name not in schema_editor.connection.introspection.table_names(cursor):
            raise RuntimeError(
                'The Chapter table is missing; apply chapter.0001_initial first.'
            )
        columns = {
            column.name
            for column in schema_editor.connection.introspection.get_table_description(
                cursor,
                table_name,
            )
        }

    if 'chapter_id' in columns:
        return
    if 'id' not in columns:
        raise RuntimeError(
            'The Chapter table has neither an id nor a chapter_id column.'
        )

    schema_editor.execute(
        'ALTER TABLE {} RENAME COLUMN {} TO {}'.format(
            schema_editor.quote_name(table_name),
            schema_editor.quote_name('id'),
            schema_editor.quote_name('chapter_id'),
        )
    )


class Migration(migrations.Migration):
    dependencies = [
        ('chapter', '0001_initial'),
    ]

    operations = [
        migrations.RunPython(
            align_chapter_primary_key,
            migrations.RunPython.noop,
        ),
    ]
