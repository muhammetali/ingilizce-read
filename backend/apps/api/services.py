import hashlib
import secrets

from .models import StaffToken


def issue_token(record: StaffToken) -> str:
    """Save the record with a new token and return the token, which cannot be read again afterwards."""
    token = secrets.token_urlsafe(32)
    record.token_hash = _hash(token)
    record.save()
    return token


def staff_of(token: str):
    """The user a token belongs to, or None when it is unknown or its owner is no longer staff."""
    record = StaffToken.objects.select_related("user").filter(token_hash=_hash(token)).first()
    return record.user if record and record.user.is_active and record.user.is_staff else None


def _hash(token: str) -> str:
    # A plain hash is enough: the token is 256 random bits, not a password somebody chose.
    return hashlib.sha256(token.encode()).hexdigest()
