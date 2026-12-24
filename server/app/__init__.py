import os
import warnings
from datetime import timedelta

from dotenv import load_dotenv
from flask import Flask, jsonify
from flask_cors import CORS
from flask_jwt_extended import JWTManager
from pymongo import MongoClient
from werkzeug.exceptions import HTTPException

from app.models.device import DeviceModel
from app.models.pantry import PantryModel
from app.routes import init_routes
from app.validation import ValidationError

load_dotenv()


def _jwt_secret():
    secret = os.getenv("JWT_SECRET_KEY")
    if secret:
        return secret
    # The fallback is public (it is in this repo), so anyone could forge a
    # login with it. Render sets RENDER=true, so refuse to start there.
    if os.getenv("RENDER"):
        raise RuntimeError("Set JWT_SECRET_KEY in Render's environment settings")
    warnings.warn("JWT_SECRET_KEY is not set - using the insecure local dev secret")
    return "insecure-dev-only-secret-do-not-deploy"


def create_app():
    app = Flask(__name__)
    CORS(app)

    app.config["JWT_SECRET_KEY"] = _jwt_secret()
    app.config["JWT_ACCESS_TOKEN_EXPIRES"] = timedelta(days=7)
    JWTManager(app)

    client = MongoClient(os.getenv("URI"))
    app.db = client[os.getenv("MONGO_DB", "test")]
    app.pantries = PantryModel(app.db)
    app.devices = DeviceModel(app.db)

    init_routes(app)

    @app.get("/")
    def health():
        return jsonify({"status": "ok"})

    @app.errorhandler(ValidationError)
    def bad_input(error):
        return jsonify({"message": str(error)}), 400

    @app.errorhandler(HTTPException)
    def http_error(error):
        return jsonify({"message": error.description}), error.code

    @app.errorhandler(Exception)
    def unexpected_error(error):
        app.logger.exception("Unhandled error")
        return jsonify({"message": "Something went wrong. Please try again."}), 500

    return app
