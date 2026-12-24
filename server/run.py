"""Local development server. Production runs gunicorn "app:create_app()"."""

from app import create_app

if __name__ == "__main__":
    create_app().run(port=3000, debug=True)
