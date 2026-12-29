from django.http import HttpRequest
from ninja.security import HttpBearer

from .services import staff_of


class StaffTokenAuth(HttpBearer):
    def authenticate(self, request: HttpRequest, token: str):
        return staff_of(token)
