from datetime import datetime, timezone

EARTH_RADIUS_MILES = 3963.2
ALERT_RADIUS_MILES = 10


class DeviceModel:
    """
    One document per iPhone:
        device_token    APNs token
        favorites       ids of favorite pantries
        location        rounded GeoJSON point, missing if location is off
        alerts_enabled  the on/off switch in the app
    """

    def __init__(self, db):
        self.collection = db["device_tokens"]
        self.collection.create_index("device_token", unique=True)

    def register(self, token, fields, clear_location=False):
        now = datetime.now(timezone.utc)
        update = {
            "$set": {**fields, "updated_at": now},
            "$setOnInsert": {"created_at": now},
        }
        if clear_location:
            update["$unset"] = {"location": ""}
        self.collection.update_one({"device_token": token}, update, upsert=True)

    def remove(self, tokens):
        self.collection.delete_many({"device_token": {"$in": tokens}})

    def tokens_to_alert(self, pantry_id, location):
        """Phones that favorited the pantry OR were last seen within 10 miles of it."""
        reasons = [{"favorites": str(pantry_id)}]
        if location:
            reasons.append({
                "location": {
                    "$geoWithin": {
                        "$centerSphere": [
                            location["coordinates"],
                            ALERT_RADIUS_MILES / EARTH_RADIUS_MILES,
                        ]
                    }
                }
            })
        devices = self.collection.find(
            {"alerts_enabled": {"$ne": False}, "$or": reasons}, {"device_token": 1}
        )
        return [d["device_token"] for d in devices]
