"""Every page of the admin panel opens, also for models that are added later."""

import pytest
from django.contrib import admin
from django.urls import reverse

from apps.curriculum.services import seed_curriculum

MODELS = sorted(admin.site._registry, key=lambda model: model._meta.label)


@pytest.mark.django_db
@pytest.mark.parametrize("model", MODELS, ids=lambda model: model._meta.label)
def test_the_list_and_the_forms_of_a_model_open(admin_client, model):
    seed_curriculum()
    name = f"admin:{model._meta.app_label}_{model._meta.model_name}"
    assert admin_client.get(reverse(f"{name}_changelist")).status_code == 200
    if admin.site._registry[model].has_add_permission(admin_client.get("/").wsgi_request):
        assert admin_client.get(reverse(f"{name}_add")).status_code == 200
    record = model._default_manager.first()
    if record:
        assert admin_client.get(reverse(f"{name}_change", args=[record.pk])).status_code == 200


@pytest.mark.django_db
def test_the_panel_needs_a_login(client):
    response = client.get(reverse("admin:index"))
    assert response.status_code == 302
    assert "/login/" in response.url
