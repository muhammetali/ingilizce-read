from django.conf import settings
from django.contrib import admin
from django.urls import path

from apps.api.api import api
from apps.api.errors import API_PATH

urlpatterns = [
    path(API_PATH, api.urls),
    path(f"{settings.ADMIN_PATH.strip('/')}/", admin.site.urls),
]
