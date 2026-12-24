"""
Apple push notifications.

When a pantry posts, phones that favorited it or are within 10 miles get the post.

Environment variables:
    APNS_KEY_ID        Key ID of the .p8 key
    APNS_TEAM_ID       Apple team that owns the key
    APNS_PRIVATE_KEY   Contents of the .p8 file (\\n for newlines is fine)
      or APNS_PRIVATE_KEY_PATH  Path to the .p8 file, for local development
    APNS_BUNDLE_ID     Must match the App Store app: com.tcsm.pantrylink

App Store and TestFlight tokens only work on Apple's production host, Xcode
builds only on sandbox. We try production first, then sandbox.
"""

import os
import threading
import time
from collections import Counter

import httpx
import jwt

from app.services.geocoding import geocode

PRODUCTION_HOST = "https://api.push.apple.com"
SANDBOX_HOST = "https://api.sandbox.push.apple.com"
DEFAULT_BUNDLE_ID = "com.tcsm.pantrylink"

# The app was deleted or the token is no longer valid, so forget the phone.
# DeviceTokenNotForTopic is deliberately not here: it means APNS_BUNDLE_ID is
# wrong, and removing those phones would throw away good tokens.
DEAD_TOKEN_REASONS = {"Unregistered", "ExpiredToken", "BadDeviceToken"}

MAX_BODY_LENGTH = 200


class APNsService:
    def __init__(self):
        self.key_id = os.environ.get("APNS_KEY_ID", "").strip()
        self.team_id = os.environ.get("APNS_TEAM_ID", "").strip()
        self.bundle_id = os.environ.get("APNS_BUNDLE_ID", "").strip() or DEFAULT_BUNDLE_ID
        self.private_key = self._load_private_key()
        self._token = None
        self._token_issued_at = 0
        self._lock = threading.Lock()

    @staticmethod
    def _load_private_key():
        key = os.environ.get("APNS_PRIVATE_KEY", "")
        path = os.environ.get("APNS_PRIVATE_KEY_PATH", "")
        if not key and path and os.path.exists(path):
            with open(path) as f:
                key = f.read()
        return key.replace("\\n", "\n").strip()

    def is_configured(self):
        return all([self.key_id, self.team_id, self.private_key])

    def _auth_token(self):
        """Apple wants this token refreshed every 20 to 60 minutes."""
        with self._lock:
            if self._token is None or time.time() - self._token_issued_at > 40 * 60:
                self._token_issued_at = int(time.time())
                self._token = jwt.encode(
                    {"iss": self.team_id, "iat": self._token_issued_at},
                    self.private_key,
                    algorithm="ES256",
                    headers={"kid": self.key_id},
                )
            return self._token

    def _post(self, client, host, device_token, payload):
        """None if Apple accepted it, otherwise Apple's reason."""
        response = client.post(
            f"{host}/3/device/{device_token}",
            json=payload,
            headers={
                "authorization": f"bearer {self._auth_token()}",
                "apns-topic": self.bundle_id,
                "apns-push-type": "alert",
                "apns-priority": "10",
            },
        )
        if response.status_code == 200:
            return None
        try:
            return response.json()["reason"]
        except (ValueError, KeyError):
            return f"HTTP {response.status_code}"

    def send(self, device_tokens, title, body, data):
        """Returns {"sent": int, "failures": Counter of reasons, "dead_tokens": [str]}."""
        results = {"sent": 0, "failures": Counter(), "dead_tokens": []}
        if not device_tokens:
            return results
        if not self.is_configured():
            print("Push skipped: set APNS_KEY_ID, APNS_TEAM_ID and APNS_PRIVATE_KEY")
            return results

        payload = {
            "aps": {"alert": {"title": title, "body": body}, "sound": "default"},
            **data,
        }
        with httpx.Client(http2=True, timeout=15) as client:
            for token in device_tokens:
                try:
                    reason = self._post(client, PRODUCTION_HOST, token, payload)
                    if reason == "BadDeviceToken":
                        reason = self._post(client, SANDBOX_HOST, token, payload)
                except httpx.HTTPError as error:
                    reason = type(error).__name__

                if reason is None:
                    results["sent"] += 1
                    continue
                results["failures"][reason] += 1
                if reason in DEAD_TOKEN_REASONS:
                    results["dead_tokens"].append(token)
        return results


_service = None


def get_apns_service():
    """One shared instance: Apple rejects senders that make a new auth token too often."""
    global _service
    if _service is None:
        _service = APNsService()
    return _service


def send_stream_alerts(pantries, devices, pantry, message):
    """Sends one post to everyone who should get it."""
    service = get_apns_service()

    # Pantries from before 2.0 have no coordinates yet, so look them up once.
    location = pantry.get("location")
    if not location and pantry.get("address"):
        location = geocode(pantry["address"])
        if location:
            pantries.update(pantry["_id"], {"location": location})

    body = message if len(message) <= MAX_BODY_LENGTH else message[: MAX_BODY_LENGTH - 1] + "…"
    results = service.send(
        devices.tokens_to_alert(pantry["_id"], location),
        title=pantry.get("name") or "PantryLink",
        body=body,
        data={"pantry_id": str(pantry["_id"])},
    )
    if results["dead_tokens"]:
        devices.remove(results["dead_tokens"])

    print(
        f"Push results for {service.bundle_id}: {results['sent']} sent, "
        f"{sum(results['failures'].values())} failed {dict(results['failures'])}, "
        f"{len(results['dead_tokens'])} old phones removed",
        flush=True,
    )
    if results["failures"]["DeviceTokenNotForTopic"]:
        print("DeviceTokenNotForTopic: APNS_BUNDLE_ID doesn't match the installed app", flush=True)
    return results


def notify_stream_post(pantries, devices, pantry, message):
    """Runs in the background so posting stays instant for the pantry."""

    def run():
        try:
            send_stream_alerts(pantries, devices, pantry, message)
        except Exception as error:
            print(f"Sending alerts failed: {error!r}", flush=True)

    threading.Thread(target=run, daemon=True).start()
