from django.contrib.auth import get_user_model
from django.contrib.auth.password_validation import validate_password
from django.db import transaction
from rest_framework import serializers
from rest_framework.exceptions import AuthenticationFailed
from rest_framework_simplejwt.serializers import TokenObtainPairSerializer

from chapter.models import Chapter
from .models import AccessLog, AdminUser
from .permissions import role_for


class AdminUserSerializer(serializers.ModelSerializer):
    user_id = serializers.IntegerField(read_only=True)
    email = serializers.EmailField(source='user.email')
    password = serializers.CharField(write_only=True, required=False, min_length=8)
    chapter = serializers.PrimaryKeyRelatedField(
        queryset=Chapter.objects.all(),
        allow_null=True,
        required=False,
    )

    class Meta:
        model = AdminUser
        fields = (
            'user_id',
            'name',
            'email',
            'contact_number',
            'role',
            'chapter',
            'password',
        )

    def validate_email(self, email):
        user_model = get_user_model()
        if len(email) > user_model._meta.get_field('username').max_length:
            raise serializers.ValidationError(
                'Email must be no longer than the username field allows.'
            )
        users = user_model.objects.filter(email__iexact=email)
        if self.instance:
            users = users.exclude(pk=self.instance.user_id)
        if users.exists():
            raise serializers.ValidationError('A user with this email already exists.')
        return email

    def validate_password(self, password):
        email = self.initial_data.get('email')
        if email is None and self.instance is not None:
            email = self.instance.user.email
        user = get_user_model()(username=email or '', email=email or '')
        validate_password(password, user=user)
        return password

    def validate(self, attrs):
        role = attrs.get('role', getattr(self.instance, 'role', None))
        chapter = attrs.get(
            'chapter',
            getattr(self.instance, 'chapter', None),
        )
        if role == AdminUser.Role.CHAPTER_HEAD and chapter is None:
            raise serializers.ValidationError(
                {'chapter': 'A chapter head must be assigned to a chapter.'}
            )
        if role in (AdminUser.Role.APPROVER, AdminUser.Role.ADMIN) and chapter:
            raise serializers.ValidationError(
                {'chapter': 'Approvers and admins cannot be assigned to a chapter.'}
            )
        if self.instance is None and not self.initial_data.get('password'):
            raise serializers.ValidationError(
                {'password': 'A password is required when creating a user.'}
            )
        return attrs

    @transaction.atomic
    def create(self, validated_data):
        user_data = validated_data.pop('user')
        email = user_data['email']
        password = validated_data.pop('password')
        user = get_user_model().objects.create_user(
            username=email,
            email=email,
            password=password,
            is_staff=validated_data['role'] == AdminUser.Role.ADMIN,
        )
        return AdminUser.objects.create(user=user, **validated_data)

    @transaction.atomic
    def update(self, instance, validated_data):
        user_data = validated_data.pop('user', {})
        email = user_data.get('email')
        password = validated_data.pop('password', None)
        if email is not None:
            instance.user.email = email
            instance.user.username = email
        if password:
            instance.user.set_password(password)
        if email is not None or password:
            instance.user.is_staff = (
                validated_data.get('role', instance.role) == AdminUser.Role.ADMIN
            )
            instance.user.save()
        elif 'role' in validated_data:
            instance.user.is_staff = validated_data['role'] == AdminUser.Role.ADMIN
            instance.user.save(update_fields=['is_staff'])
        return super().update(instance, validated_data)



class EmailTokenObtainPairSerializer(TokenObtainPairSerializer):
    email = serializers.EmailField()

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.fields.pop(self.username_field, None)

    def validate(self, attrs):
        email = attrs['email'].strip()

        # Find the Django user using their email address.
        user_model = get_user_model()
        user = user_model.objects.filter(
            email__iexact=email
        ).first()

        # Django authenticates using username by default.
        # Therefore, use the actual username stored in the database.
        username = user.get_username() if user else email

        credentials = {
            self.username_field: username,
            'password': attrs['password'],
        }

        token_data = super().validate(credentials)

        # Check whether this account has staff access.
        role = role_for(self.user)

        if role is None:
            raise AuthenticationFailed(
                'This account does not have staff access.'
            )

        request = self.context.get('request')
        profile = getattr(self.user, 'admin_profile', None)

        AccessLog.objects.create(
            user=self.user,
            actor_name=(
                profile.name if profile else self.user.get_username()
            ),
            action='Logged in',
            ip_address=request.META.get('REMOTE_ADDR') if request else None,
        )

        return token_data



class AccessLogSerializer(serializers.ModelSerializer):
    actor = serializers.CharField(source='actor_name', read_only=True)
    at = serializers.DateTimeField(source='occurred_at', read_only=True)

    class Meta:
        model = AccessLog
        fields = ('actor', 'action', 'at', 'ip_address')
