# PantryLink

Find food pantries near you, and get an alert when one posts an update.

[Website](https://pantrylink.org) · [App Store](https://apps.apple.com/us/app/pantrylink/id6754800608)

Winner of the 2025 Congressional App Challenge for New Jersey's 12th District.

## How it works

- **The app** shows nearby pantries and a stream of their posts. There is no login. Favorites are saved on the phone.
- **The website** lets a pantry sign in, write posts and delete its own. It can't see or change another pantry's.
- **The server** stores everything in MongoDB. When a pantry posts, it alerts phones that saved the pantry or were last seen within 10 miles of it.

| Folder | What it is | Built with |
| --- | --- | --- |
| `PantryLink/` | iOS app | SwiftUI, iOS 17+ |
| `ClientReact/` | Landing page and pantry stream page | React, Mantine, Vite |
| `server/` | API and push notifications | Flask, MongoDB, bcrypt |

## Run it locally

**Server** (needs Python 3.10+ and a MongoDB)

```bash
cd server
python3 -m venv venv && source venv/bin/activate
pip install -r requirements-dev.txt
cp .env.example .env   # then fill in URI
python run.py          # http://localhost:3000
```

**Website** (needs Node 20.19+ or 22.12+)

```bash
cd ClientReact
npm install
echo "VITE_API_BASE_URL=http://localhost:3000" > .env.local   # leave out to use the live server
npm run dev            # http://localhost:5173
```

**App**: open `PantryLink/PantryLink.xcodeproj` and run. It uses the live server unless you add the launch argument
`-API_BASE_URL http://localhost:3000` to the scheme.

## Tests

```bash
cd server && pytest                               # needs MongoDB; set TEST_MONGO_URI if it isn't on localhost
cd ClientReact && npm run lint && npm run build
```

GitHub runs both on every pull request.

## Making changes

1. Branch from `development`: `feature/...`, `fix/...` or `chore/...`
2. Open a pull request into `development`
3. `development` is merged into `main` for each release

## Deploying

The server runs on Render with `gunicorn "app:create_app()"`. Its settings are listed in
[`server/.env.example`](server/.env.example). Two matter most:

- `JWT_SECRET_KEY`: the server won't start on Render without it.
- `APNS_BUNDLE_ID`: must be `com.tcsm.pantrylink`, the App Store app's ID. Otherwise Apple rejects every alert with
  `DeviceTokenNotForTopic`.

After each post, the server log shows how many alerts were sent and Apple's reason for any that failed.

`server/app/routes/legacy_routes.py` only supports app version 1.3. Delete it once 2.0 is live.

## Team

Joshua Sambol, Nipur Bhavsar, Michael Youtz and Naisha Singh, the Yellow Team at theCoderSchool Montgomery. Special thanks
to our teacher, Sina Hernandez.
