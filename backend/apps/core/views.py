from django.conf import settings
from django.contrib import messages
from django.http import HttpRequest, HttpResponse, HttpResponseRedirect
from django.urls import reverse
from django.views.csrf import csrf_failure as refuse


def csrf_failure(request: HttpRequest, reason: str = "") -> HttpResponse:
    """What a request without a valid form token gets.

    Every login gives the browser a new token, so a login page that was open in another tab is outdated from then on.
    Its form is not accepted, but it leads back to the login page: that one goes on by itself when the browser is logged
    in already, and has a valid form otherwise. Without cookies that would go round in circles, so it is refused.
    """
    if request.path != reverse("admin:login") or settings.CSRF_COOKIE_NAME not in request.COOKIES:
        return refuse(request, reason)
    if not request.user.is_authenticated:
        messages.warning(request, "Giriş sayfası eskimişti. Lütfen yeniden gir.")
    return HttpResponseRedirect(request.get_full_path())
