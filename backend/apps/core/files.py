"""Working files for the browser of a staff member. Published files are served by the web server, not from here."""

import re

from django.db.models.fields.files import FieldFile
from django.http import HttpRequest, HttpResponse

_TYPES = {"m4a": "audio/mp4", "wav": "audio/wav"}
_RANGE = re.compile(r"bytes=(\d*)-(\d*)")


def sound_response(request: HttpRequest, file: FieldFile) -> HttpResponse:
    """The file, or the part of it that the browser asks for: Safari plays no sound from a server without parts."""
    with file.open("rb") as opened:
        data = opened.read()
    size, headers = len(data), {"Accept-Ranges": "bytes", "Cache-Control": "private, no-cache"}
    content_type = _TYPES[file.name.rpartition(".")[2]]
    asked = _RANGE.fullmatch(request.headers.get("Range", ""))
    if not asked or asked.groups() == ("", ""):
        return HttpResponse(data, content_type=content_type, headers=headers)
    first, last = asked.groups()
    start = int(first) if first else max(size - int(last), 0)
    end = min(int(last), size - 1) if first and last else size - 1
    if start > end:
        return HttpResponse(status=416, headers=headers | {"Content-Range": f"bytes */{size}"})
    headers["Content-Range"] = f"bytes {start}-{end}/{size}"
    return HttpResponse(data[start : end + 1], status=206, content_type=content_type, headers=headers)
