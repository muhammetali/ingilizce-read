"""Asks the server in this container whether it works: `python -m config.health`. Docker does so every few seconds."""

import urllib.request

from django.conf import settings

if __name__ == "__main__":
    # As the proxy in front would ask; the live server answers no other request.
    headers = {"Host": settings.ALLOWED_HOSTS[0], "X-Forwarded-Proto": "https"}
    urllib.request.urlopen(urllib.request.Request("http://localhost:8000/v1/health", headers=headers), timeout=3)
