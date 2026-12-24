from app.routes import device_routes, legacy_routes, pantry_routes


def init_routes(app):
    app.register_blueprint(pantry_routes.blueprint, url_prefix="/pantry")
    app.register_blueprint(device_routes.blueprint, url_prefix="/device")
    app.register_blueprint(legacy_routes.blueprint)
