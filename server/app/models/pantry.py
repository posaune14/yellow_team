import re
from datetime import datetime, timezone

from bson import ObjectId

LEGACY_DATE_FORMAT = "%m/%d/%Y %I:%M %p"

# Never sent to clients
PRIVATE_FIELDS = {"password": 0}


def _iso(moment):
    return moment.strftime("%Y-%m-%dT%H:%M:%SZ")


def _created_at(post):
    """Posts from before 2.0 only have a text date, written in the server's time (UTC)."""
    if post.get("created_at"):
        return post["created_at"]
    try:
        return _iso(datetime.strptime(post.get("date", ""), LEGACY_DATE_FORMAT))
    except (TypeError, ValueError):
        return None


def public_post(post):
    return {
        "id": post.get("id"),
        "message": post.get("message", ""),
        "date": post.get("date", ""),
        "created_at": _created_at(post),
    }


def _coordinates(location):
    if not location:
        return None
    longitude, latitude = location["coordinates"]
    return {"latitude": latitude, "longitude": longitude}


class PantryModel:
    def __init__(self, db):
        self.collection = db["pantries"]

    # --- Accounts ---

    def create(self, fields, password_hash):
        doc = {**fields, "password": password_hash, "stream": []}
        return self.collection.insert_one(doc).inserted_id

    def find(self, pantry_id):
        if not ObjectId.is_valid(pantry_id):
            return None
        return self.collection.find_one({"_id": ObjectId(pantry_id)})

    def find_by_username(self, username):
        """Exact match first, then ignoring upper/lower case."""
        return self.collection.find_one({"username": username}) or self.collection.find_one(
            {"username": {"$regex": f"^{re.escape(username)}$", "$options": "i"}}
        )

    def update(self, pantry_id, fields):
        self.collection.update_one({"_id": pantry_id}, {"$set": fields})

    # --- Lists ---

    def all_public(self):
        """Every pantry with its posts, for the app."""
        pantries = self.collection.find(
            {},
            {"name": 1, "address": 1, "email": 1, "phone_number": 1, "website": 1, "location": 1, "stream": 1, "stock": 1},
        )
        return [
            {
                "_id": str(p["_id"]),
                "name": p.get("name", ""),
                "address": p.get("address"),
                "email": p.get("email"),
                "phone_number": p.get("phone_number"),
                "website": p.get("website"),
                "coordinates": _coordinates(p.get("location")),
                "stream": [public_post(post) for post in p.get("stream") or []],
                # Only app version 1.3 reads this. Remove with legacy_routes.py.
                "stock": [_legacy_stock_item(item) for item in p.get("stock") or []],
            }
            for p in pantries
        ]

    def account(self, pantry_id):
        """One pantry's own view of its account and posts, newest post first."""
        self._add_missing_post_ids(pantry_id)
        p = self.collection.find_one({"_id": pantry_id}, PRIVATE_FIELDS)
        return {
            "_id": str(p["_id"]),
            "username": p.get("username", ""),
            "name": p.get("name", ""),
            "address": p.get("address") or "",
            "email": p.get("email") or "",
            "phone_number": p.get("phone_number") or "",
            "website": p.get("website") or "",
            "on_map": bool(p.get("location")),
            "stream": [public_post(post) for post in reversed(p.get("stream") or [])],
        }

    # --- Stream ---

    def add_post(self, pantry_id, message):
        now = datetime.now(timezone.utc)
        post = {
            "id": str(ObjectId()),
            "message": message,
            "date": now.strftime(LEGACY_DATE_FORMAT),
            "created_at": _iso(now),
        }
        self.collection.update_one({"_id": pantry_id}, {"$push": {"stream": post}})
        return public_post(post)

    def delete_post(self, pantry_id, post_id):
        result = self.collection.update_one(
            {"_id": pantry_id}, {"$pull": {"stream": {"id": post_id}}}
        )
        return result.modified_count > 0

    def _add_missing_post_ids(self, pantry_id):
        """Posts from before 2.0 have no id, so they couldn't be deleted by id."""
        stream = self.collection.find_one({"_id": pantry_id}, {"stream": 1}).get("stream") or []
        if all(post.get("id") for post in stream):
            return
        updated = [post if post.get("id") else {**post, "id": str(ObjectId())} for post in stream]
        # Only write if nothing was posted or deleted in the meantime.
        self.collection.update_one(
            {"_id": pantry_id, "stream": stream}, {"$set": {"stream": updated}}
        )


def _legacy_stock_item(item):
    current, full = item.get("current") or 0, item.get("full") or 0
    return {
        "name": item.get("name", ""),
        "current": current,
        "full": full,
        "type": item.get("type") or "",
        "ratio": round(current / full, 1) if full else 0,
    }
