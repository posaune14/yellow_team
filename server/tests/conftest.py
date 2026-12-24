"""Tests need a MongoDB, by default on localhost. They only use their own database."""

import os

os.environ["URI"] = os.getenv("TEST_MONGO_URI", "mongodb://localhost:27017")
os.environ["MONGO_DB"] = "pantrylink_test"
os.environ["JWT_SECRET_KEY"] = "test-secret-that-is-long-enough-for-hs256"
for name in ("APNS_KEY_ID", "APNS_TEAM_ID", "APNS_PRIVATE_KEY", "APNS_PRIVATE_KEY_PATH", "APNS_BUNDLE_ID"):
    os.environ[name] = ""

import pytest

from app import create_app
from app.routes import pantry_routes

SKILLMAN = {"type": "Point", "coordinates": [-74.6747, 40.4269]}


@pytest.fixture
def alerts(monkeypatch):
    """Posts that would have triggered alerts, as (pantry name, message)."""
    sent = []
    monkeypatch.setattr(
        pantry_routes,
        "notify_stream_post",
        lambda pantries, devices, pantry, message: sent.append((pantry["name"], message)),
    )
    return sent


@pytest.fixture
def app(monkeypatch, alerts):
    monkeypatch.setattr(pantry_routes, "geocode", lambda address: SKILLMAN)
    app = create_app()
    for name in app.db.list_collection_names():
        app.db[name].delete_many({})
    return app


@pytest.fixture
def client(app):
    return app.test_client()


@pytest.fixture
def sign_up(client):
    def run(username="montgomery", **changes):
        body = {
            "username": username,
            "password": "correct horse",
            "name": f"{username} pantry",
            "address": "373 Burnt Hill Road, Skillman, NJ 08558",
            "email": "hello@example.org",
            "phone_number": "609-555-0100",
            **changes,
        }
        response = client.post("/pantry/create", json=body)
        assert response.status_code == 201, response.json
        return response.json["pantry"], {"Authorization": f"Bearer {response.json['token']}"}

    return run
