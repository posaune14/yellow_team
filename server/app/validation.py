"""Small helpers for checking request bodies."""

from flask import request


class ValidationError(Exception):
    """Bad input. The message is shown to the user with a 400."""


def json_body():
    data = request.get_json(silent=True)
    if not isinstance(data, dict):
        raise ValidationError("Expected a JSON object")
    return data


def text(data, key, label, max_length=200, required=True):
    """A trimmed string from the body. Anything but a string is rejected."""
    value = data.get(key)
    if value is None:
        value = ""
    if not isinstance(value, str):
        raise ValidationError(f"{label} must be text")
    value = value.strip()
    if required and not value:
        raise ValidationError(f"{label} is required")
    if len(value) > max_length:
        raise ValidationError(f"{label} must be {max_length} characters or fewer")
    return value


def password(data, key, label="Password"):
    """Passwords are never trimmed. bcrypt only reads the first 72 bytes."""
    value = data.get(key)
    if not isinstance(value, str) or len(value) < 8:
        raise ValidationError(f"{label} must be at least 8 characters")
    if len(value.encode()) > 72:
        raise ValidationError(f"{label} is too long")
    return value
