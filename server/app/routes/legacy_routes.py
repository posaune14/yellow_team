"""
Only here so app version 1.3 keeps working until people update to 2.0.
Once 2.0 is live, delete this file and "stock" in PantryModel.all_public.
"""

import re

from flask import Blueprint, current_app, jsonify
from flask_bcrypt import check_password_hash, generate_password_hash

from app.validation import json_body, text

blueprint = Blueprint("legacy_routes", __name__)


def _find_user(username):
    return current_app.db["users"].find_one(
        {"username": {"$regex": f"^{re.escape(username)}$", "$options": "i"}}
    )


@blueprint.post("/auth/log_in")
def log_in():
    data = json_body()
    user = _find_user(text(data, "username", "Username"))
    given = data.get("password")
    if not user or not isinstance(given, str) or not check_password_hash(user["password"], given):
        return jsonify({"error": "Incorrect username or password"}), 401
    user.pop("password")
    user["_id"] = str(user["_id"])
    return jsonify({"user_database": user})


@blueprint.post("/user/create")
def create_user():
    data = json_body()
    user = {
        key: text(data, key, key.replace("_", " ").capitalize())
        for key in ("username", "first_name", "last_name", "email", "phone_number")
    }
    plain = data.get("password")
    if not isinstance(plain, str) or not plain:
        return jsonify({"message": "Password is required"}), 400
    if _find_user(user["username"]):
        return jsonify({"message": "Username is already taken. Please choose a different username."}), 409
    user["password"] = generate_password_hash(plain).decode("utf-8")
    result = current_app.db["users"].insert_one(user)
    return jsonify({"_id": str(result.inserted_id)}), 201


@blueprint.delete("/user/delete")
def delete_user():
    user = _find_user(text(json_body(), "username", "Username"))
    if not user:
        return jsonify({"message": "User not found"}), 404
    current_app.db["users"].delete_one({"_id": user["_id"]})
    return jsonify({"message": "Account deleted successfully"})
