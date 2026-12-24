"""
Apple Push Notification service (APNs) for PantryLink.

Every time a pantry posts to its stream, every registered device gets:
    "<Pantry name> posted an update"

Configuration (environment variables):
    APNS_KEY_ID           Key ID of the .p8 auth key (e.g. 3Z8GQ825TJ)
    APNS_TEAM_ID          Apple Developer Team ID that owns the key
    APNS_PRIVATE_KEY      Contents of the .p8 file (\\n-escaped newlines are OK)
      or APNS_PRIVATE_KEY_PATH  Path to the .p8 file (handy for local dev)
    APNS_BUNDLE_ID        App bundle ID (default com.sambol.pantrylink)

Device tokens from App Store / TestFlight builds only work against the
production APNs host, while Xcode debug builds only work against sandbox.
We send to production first and automatically retry on sandbox when APNs
says the token belongs to the other environment, so both kinds of installs
get notified without any configuration.
"""

import os
import threading
import time

import httpx
import jwt

PRODUCTION_HOST = "https://api.push.apple.com"
SANDBOX_HOST = "https://api.sandbox.push.apple.com"

# APNs reasons meaning "this token is dead, stop sending to it".
DEAD_TOKEN_REASONS = {"Unregistered", "DeviceTokenNotForTopic", "ExpiredToken"}


class APNsService:
    def __init__(self):
        self.key_id = os.environ.get("APNS_KEY_ID", "").strip()
        self.team_id = os.environ.get("APNS_TEAM_ID", "").strip()
        self.bundle_id = os.environ.get("APNS_BUNDLE_ID", "com.sambol.pantrylink").strip()
        self.private_key = self._load_private_key()

        self._token = None
        self._token_issued_at = 0
        self._lock = threading.Lock()

    @staticmethod
    def _load_private_key():
        key = os.environ.get("APNS_PRIVATE_KEY", "")
        path = os.environ.get("APNS_PRIVATE_KEY_PATH", "")
        if not key and path and os.path.exists(path):
            with open(path, "r") as f:
                key = f.read()
        return key.replace("\\n", "\n").strip()

    def is_configured(self):
        return all([self.key_id, self.team_id, self.private_key])

    def _auth_token(self):
        """Provider JWT. Apple wants it refreshed between 20 and 60 minutes."""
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
        reason = None
        if response.status_code != 200:
            try:
                reason = response.json().get("reason")
            except Exception:
                reason = response.text
        return response.status_code, reason

    def send_to_all(self, device_tokens, title, body, data=None):
        """
        Send one alert to every token. Returns
        {"sent": int, "failed": int, "dead_tokens": [str]}.
        """
        results = {"sent": 0, "failed": 0, "dead_tokens": []}
        if not device_tokens:
            return results
        if not self.is_configured():
            print("APNs not configured (set APNS_KEY_ID, APNS_TEAM_ID, APNS_PRIVATE_KEY) - skipping")
            results["failed"] = len(device_tokens)
            return results

        payload = {
            "aps": {
                "alert": {"title": title, "body": body},
                "sound": "default",
            }
        }
        if data:
            payload.update(data)

        # One HTTP/2 connection per host, reused for every device.
        with httpx.Client(http2=True, timeout=15.0) as client:
            for token in device_tokens:
                try:
                    status, reason = self._post(client, PRODUCTION_HOST, token, payload)
                    if status == 400 and reason == "BadDeviceToken":
                        # Token is from a debug (sandbox) build.
                        status, reason = self._post(client, SANDBOX_HOST, token, payload)

                    if status == 200:
                        results["sent"] += 1
                        continue

                    results["failed"] += 1
                    if status == 410 or reason in DEAD_TOKEN_REASONS or reason == "BadDeviceToken":
                        results["dead_tokens"].append(token)
                    else:
                        print(f"APNs error {status} ({reason}) for token {token[:10]}...")
                except Exception as e:
                    results["failed"] += 1
                    print(f"APNs request failed for token {token[:10]}...: {e}")

        print(f"Push results: {results['sent']} sent, {results['failed']} failed, "
              f"{len(results['dead_tokens'])} dead tokens removed")
        return results


_service = None


def get_apns_service():
    global _service
    if _service is None:
        _service = APNsService()
    return _service


def notify_stream_post(pantry_name, mongo):
    """
    Notify every registered device that a pantry posted an update.
    Runs in a background thread so posting stays instant for the pantry.
    """
    from app.models.device_token import DeviceTokenModel

    def run():
        try:
            model = DeviceTokenModel(mongo)
            tokens = model.get_all_active_tokens()
            results = get_apns_service().send_to_all(
                tokens,
                title="PantryLink",
                body=f"{pantry_name} posted an update",
                data={"type": "stream_update", "pantry_name": pantry_name},
            )
            for token in results["dead_tokens"]:
                model.deactivate_token(token)
        except Exception as e:
            print(f"Error sending stream notifications: {e}")

    threading.Thread(target=run, daemon=True).start()
