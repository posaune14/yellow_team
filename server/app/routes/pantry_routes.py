"""
Pantry accounts and streams.

Everything under /me works on the logged-in pantry, taken from its token.
No route accepts a pantry id, so a pantry can't touch another one's account.
"""

from functools import wraps

from flask import Blueprint, current_app, g, jsonify
from flask_bcrypt import check_password_hash, generate_password_hash
from flask_jwt_extended import create_access_token, get_jwt_identity, jwt_required

from app.services.geocoding import geocode
from app.services.push_notifications import notify_stream_post
from app.validation import ValidationError, json_body, password, text

blueprint = Blueprint("pantry_routes", __name__)

MAX_POST_LENGTH = 1000


def pantry_required(view):
    """Requires a valid token and loads that pantry into g.pantry."""

    @wraps(view)
    @jwt_required()
    def wrapper(*args, **kwargs):
        g.pantry = current_app.pantries.find(get_jwt_identity())
        if g.pantry is None:
            return jsonify({"message": "Please sign in again"}), 401
        return view(*args, **kwargs)

    return wrapper


def _details(data):
    return {
        "name": text(data, "name", "Pantry name"),
        "address": text(data, "address", "Address", max_length=300),
        "email": text(data, "email", "Email"),
        "phone_number": text(data, "phone_number", "Phone number", max_length=40),
        "website": text(data, "website", "Website", max_length=300, required=False),
    }


def _hash(plain):
    return generate_password_hash(plain).decode("utf-8")


def _session(pantry_id):
    return {
        "token": create_access_token(identity=str(pantry_id)),
        "pantry": current_app.pantries.account(pantry_id),
    }


@blueprint.get("/", strict_slashes=False)
def list_pantries():
    return jsonify({
        "pantries": current_app.pantries.all_public(),
        "message": "Pantries found and sent",  # app version 1.3 requires this key
    })


@blueprint.post("/create")
def sign_up():
    data = json_body()
    fields = {"username": text(data, "username", "Username", max_length=60), **_details(data)}
    hashed = _hash(password(data, "password"))

    if current_app.pantries.find_by_username(fields["username"]):
        return jsonify({"message": "That username is taken. Please choose another."}), 409

    fields["location"] = geocode(fields["address"])
    pantry_id = current_app.pantries.create(fields, hashed)
    return jsonify(_session(pantry_id)), 201


@blueprint.post("/login")
def log_in():
    data = json_body()
    pantry = current_app.pantries.find_by_username(text(data, "username", "Username"))
    given = data.get("password")
    # Same answer for an unknown username and a wrong password.
    if not pantry or not isinstance(given, str) or not check_password_hash(pantry["password"], given):
        return jsonify({"message": "Wrong username or password"}), 401
    return jsonify(_session(pantry["_id"]))


@blueprint.get("/me")
@pantry_required
def get_account():
    return jsonify(current_app.pantries.account(g.pantry["_id"]))


@blueprint.put("/me")
@pantry_required
def update_account():
    fields = _details(json_body())
    if fields["address"] != g.pantry.get("address") or not g.pantry.get("location"):
        fields["location"] = geocode(fields["address"])
    current_app.pantries.update(g.pantry["_id"], fields)
    return jsonify(current_app.pantries.account(g.pantry["_id"]))


@blueprint.put("/me/password")
@pantry_required
def change_password():
    data = json_body()
    current = data.get("current_password")
    if not isinstance(current, str) or not check_password_hash(g.pantry["password"], current):
        raise ValidationError("Your current password is wrong")
    current_app.pantries.update(
        g.pantry["_id"], {"password": _hash(password(data, "new_password", "New password"))}
    )
    return jsonify({"message": "Password changed"})


@blueprint.post("/me/stream")
@pantry_required
def create_post():
    message = text(json_body(), "message", "Message", max_length=MAX_POST_LENGTH)
    post = current_app.pantries.add_post(g.pantry["_id"], message)
    notify_stream_post(current_app.pantries, current_app.devices, g.pantry, message)
    return jsonify(post), 201


@blueprint.delete("/me/stream/<post_id>")
@pantry_required
def delete_post(post_id):
    if not current_app.pantries.delete_post(g.pantry["_id"], post_id):
        return jsonify({"message": "Post not found"}), 404
    return jsonify({"message": "Post deleted"})
