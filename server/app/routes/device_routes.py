"""Phones that want alerts. There are no user accounts, just a device token."""

import re

from bson import ObjectId
from flask import Blueprint, current_app, jsonify

from app.validation import ValidationError, json_body

blueprint = Blueprint("device_routes", __name__)

MAX_FAVORITES = 200


def _token(data):
    token = data.get("device_token")
    if not isinstance(token, str) or not re.fullmatch(r"[0-9a-fA-F]{32,200}", token):
        raise ValidationError("Invalid device token")
    return token


def _favorites(value):
    if not isinstance(value, list) or len(value) > MAX_FAVORITES:
        raise ValidationError("favorites must be a list of pantry ids")
    if not all(isinstance(i, str) and ObjectId.is_valid(i) for i in value):
        raise ValidationError("favorites must be a list of pantry ids")
    return value


def _location(value):
    """Rounded to 2 decimals (about half a mile) so we never store an exact spot."""
    try:
        latitude, longitude = float(value["latitude"]), float(value["longitude"])
    except (KeyError, TypeError, ValueError):
        raise ValidationError("location needs a latitude and longitude")
    if not (-90 <= latitude <= 90 and -180 <= longitude <= 180):
        raise ValidationError("location is out of range")
    return {"type": "Point", "coordinates": [round(longitude, 2), round(latitude, 2)]}


@blueprint.post("/register")
def register_device():
    """
    Body: device_token, and optionally favorites, location, alerts_enabled.
    A missing key leaves the saved value alone. "location": null erases it.
    App version 1.3 only sends its token, so it gets no alerts until it updates.
    """
    data = json_body()
    token = _token(data)

    fields = {}
    if "favorites" in data:
        fields["favorites"] = _favorites(data["favorites"])
    if "alerts_enabled" in data:
        fields["alerts_enabled"] = data["alerts_enabled"] is True
    if data.get("location") is not None:
        fields["location"] = _location(data["location"])
    clear_location = "location" in data and data["location"] is None

    current_app.devices.register(token, fields, clear_location)
    return jsonify({"message": "Device registered"}), 201


@blueprint.post("/unregister")
def unregister_device():
    current_app.devices.remove([_token(json_body())])
    return jsonify({"message": "Device unregistered"})
