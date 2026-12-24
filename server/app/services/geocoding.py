"""Turns a US street address into map coordinates with the free US Census geocoder."""

import httpx

URL = "https://geocoding.geo.census.gov/geocoder/locations/onelineaddress"


def geocode(address):
    """A GeoJSON point, or None if the address can't be found or the service is down."""
    try:
        response = httpx.get(
            URL,
            params={"address": address, "benchmark": "Public_AR_Current", "format": "json"},
            timeout=8,
        )
        response.raise_for_status()
        matches = response.json()["result"]["addressMatches"]
        if not matches:
            return None
        spot = matches[0]["coordinates"]
        return {"type": "Point", "coordinates": [spot["x"], spot["y"]]}
    except (httpx.HTTPError, KeyError, ValueError) as error:
        print(f"Geocoding failed: {error}")
        return None
