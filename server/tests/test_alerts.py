import json

import httpx
import pytest
from bson import ObjectId

from app.services import push_notifications as push

PANTRY_ID = str(ObjectId())
PANTRY_SPOT = {"type": "Point", "coordinates": [-74.6747, 40.4269]}  # Skillman, NJ
NEARBY = {"latitude": 40.3573, "longitude": -74.6672}  # Princeton, about 5 miles
FAR = {"latitude": 40.7128, "longitude": -74.0060}  # New York City, about 40 miles


def token(n):
    return f"{n:064x}"


@pytest.fixture
def register(client):
    def run(n, **fields):
        response = client.post("/device/register", json={"device_token": token(n), **fields})
        assert response.status_code == 201, response.json

    return run


def recipients(app, location=PANTRY_SPOT):
    return sorted(app.devices.tokens_to_alert(ObjectId(PANTRY_ID), location))


def test_who_gets_an_alert(app, register):
    register(1, favorites=[PANTRY_ID], location=FAR)
    register(2, favorites=[], location=NEARBY)
    register(3, favorites=[PANTRY_ID], location=NEARBY)  # both, but only once
    register(4, favorites=[str(ObjectId())], location=FAR)
    register(5, favorites=[PANTRY_ID], location=NEARBY, alerts_enabled=False)
    register(6)  # app version 1.3
    register(7, favorites=[PANTRY_ID], location=None)
    assert recipients(app) == [token(1), token(2), token(3), token(7)]


def test_pantry_not_on_the_map_only_alerts_favorites(app, register):
    register(1, favorites=[PANTRY_ID])
    register(2, location=NEARBY)
    assert recipients(app, location=None) == [token(1)]


@pytest.mark.parametrize("miles,expected", [(9.5, 1), (10.5, 0)])
def test_ten_mile_edge(app, register, miles, expected):
    longitude, latitude = PANTRY_SPOT["coordinates"]
    register(1, location={"latitude": latitude + miles / 69.17, "longitude": longitude})
    assert len(recipients(app)) == expected


def test_missing_keys_keep_saved_values_and_null_erases_location(app, register):
    register(1, favorites=[PANTRY_ID], location=NEARBY)
    register(1)
    saved = app.db["device_tokens"].find_one()
    assert saved["favorites"] == [PANTRY_ID]
    assert saved["location"]["coordinates"] == [-74.67, 40.36]  # rounded
    register(1, location=None)
    assert "location" not in app.db["device_tokens"].find_one()
    assert app.db["device_tokens"].count_documents({}) == 1


@pytest.mark.parametrize("body", [
    {},
    {"device_token": "nope"},
    {"device_token": {"$ne": None}},
    {"device_token": token(1), "favorites": "x"},
    {"device_token": token(1), "favorites": ["not an id"]},
    {"device_token": token(1), "location": {"latitude": 200, "longitude": 0}},
    {"device_token": token(1), "location": {"latitude": "nan", "longitude": 0}},
    {"device_token": token(1), "location": {"latitude": 1}},
])
def test_bad_registrations(client, body):
    assert client.post("/device/register", json=body).status_code == 400


def test_unregister(app, client, register):
    register(1)
    client.post("/device/unregister", json={"device_token": token(1)})
    assert app.db["device_tokens"].count_documents({}) == 0


class FakeApple:
    """Stands in for both Apple hosts. replies: {token: (production, sandbox)} reasons."""

    def __init__(self, replies):
        self.replies, self.requests = replies, []

    def __call__(self, request):
        self.requests.append(request)
        reasons = self.replies.get(request.url.path.rsplit("/", 1)[1], (None, None))
        reason = reasons["sandbox" in request.url.host]
        if reason is None:
            return httpx.Response(200)
        return httpx.Response(410 if reason == "Unregistered" else 400, json={"reason": reason})


@pytest.fixture
def apple(monkeypatch):
    def run(replies):
        fake = FakeApple(replies)
        real_client = httpx.Client
        monkeypatch.setattr(
            push.httpx, "Client", lambda **_: real_client(transport=httpx.MockTransport(fake))
        )
        service = push.APNsService()
        service.key_id, service.team_id, service.private_key = "key", "team", "unused"
        monkeypatch.setattr(service, "_auth_token", lambda: "token")
        monkeypatch.setattr(push, "_service", service)
        return fake

    return run


def test_sending_handles_each_reply(app, register, apple, capsys):
    for n in range(1, 6):
        register(n, favorites=[PANTRY_ID])
    fake = apple({
        token(2): ("BadDeviceToken", None),  # Xcode build: works on sandbox
        token(3): ("Unregistered", None),  # app deleted
        token(4): ("BadDeviceToken", "BadDeviceToken"),  # junk
        token(5): ("DeviceTokenNotForTopic", None),  # wrong bundle id: keep the phone
    })
    pantry = {"_id": ObjectId(PANTRY_ID), "name": "Skillman Pantry", "location": PANTRY_SPOT}
    results = push.send_stream_alerts(app.pantries, app.devices, pantry, "Fresh bread " * 50)

    assert results["sent"] == 2
    assert results["failures"] == {"Unregistered": 1, "BadDeviceToken": 1, "DeviceTokenNotForTopic": 1}
    left = {d["device_token"] for d in app.db["device_tokens"].find()}
    assert left == {token(1), token(2), token(5)}

    request = fake.requests[0]
    payload = json.loads(request.content)
    assert request.headers["apns-topic"] == "com.tcsm.pantrylink"
    assert payload["aps"]["alert"]["title"] == "Skillman Pantry"
    assert len(payload["aps"]["alert"]["body"]) == 200
    assert payload["pantry_id"] == PANTRY_ID
    assert "DeviceTokenNotForTopic" in capsys.readouterr().out


def test_first_post_looks_up_a_missing_location(app, register, apple, monkeypatch):
    apple({})
    register(1, location=NEARBY)
    pantry_id = app.pantries.create({"name": "Old pantry", "address": "373 Burnt Hill Rd"}, "hash")
    monkeypatch.setattr(push, "geocode", lambda address: PANTRY_SPOT)
    results = push.send_stream_alerts(app.pantries, app.devices, app.pantries.find(str(pantry_id)), "Hi")
    assert results["sent"] == 1
    assert app.pantries.find(str(pantry_id))["location"] == PANTRY_SPOT
