import pytest


def test_sign_up_then_log_in(client, sign_up):
    sign_up("Montgomery")
    ok = client.post("/pantry/login", json={"username": "montgomery", "password": "correct horse"})
    assert ok.status_code == 200
    assert ok.json["pantry"]["username"] == "Montgomery"


def test_password_is_stored_with_bcrypt(app, sign_up):
    sign_up()
    assert app.db["pantries"].find_one()["password"].startswith("$2b$")


@pytest.mark.parametrize("body", [
    {"username": "montgomery", "password": "wrong password"},
    {"username": "nobody", "password": "correct horse"},
    {"username": "montgomery", "password": {"$ne": None}},
    {"username": ".*", "password": "correct horse"},
])
def test_bad_log_ins(client, sign_up, body):
    sign_up()
    assert client.post("/pantry/login", json=body).status_code == 401


def test_username_must_be_text(client):
    assert client.post("/pantry/login", json={"username": {"$ne": None}, "password": "x"}).status_code == 400


def test_username_taken_ignores_case(client, sign_up):
    sign_up("montgomery")
    body = {
        "username": "MONTGOMERY", "password": "correct horse", "name": "x",
        "address": "x", "email": "x", "phone_number": "x",
    }
    assert client.post("/pantry/create", json=body).status_code == 409


@pytest.mark.parametrize("method,path", [
    ("get", "/pantry/me"),
    ("put", "/pantry/me"),
    ("put", "/pantry/me/password"),
    ("post", "/pantry/me/stream"),
    ("delete", "/pantry/me/stream/abc"),
])
def test_account_routes_need_a_login(client, method, path):
    assert getattr(client, method)(path, json={"message": "hi"}).status_code == 401


@pytest.mark.parametrize("method,path", [
    ("post", "/pantry/{id}/stream"),
    ("delete", "/pantry/{id}/stream/0"),
    ("put", "/pantry/update/{id}"),
    ("get", "/pantry/{id}/schedule"),
    ("post", "/pantry/{id}/inventory"),
    ("get", "/volunteer/get"),
    ("get", "/device/count"),
])
def test_old_open_routes_are_gone(client, sign_up, method, path):
    pantry, _ = sign_up()
    response = getattr(client, method)(path.format(id=pantry["_id"]), json={"message": "hi"})
    assert response.status_code == 404


def test_post_and_delete(client, sign_up, alerts):
    _, auth = sign_up()
    first = client.post("/pantry/me/stream", json={"message": " Fresh bread "}, headers=auth).json
    client.post("/pantry/me/stream", json={"message": "Milk"}, headers=auth)
    assert first["message"] == "Fresh bread" and first["created_at"].endswith("Z")
    assert alerts == [("montgomery pantry", "Fresh bread"), ("montgomery pantry", "Milk")]

    stream = client.get("/pantry/me", headers=auth).json["stream"]
    assert [p["message"] for p in stream] == ["Milk", "Fresh bread"]

    assert client.delete(f"/pantry/me/stream/{first['id']}", headers=auth).status_code == 200
    assert client.delete(f"/pantry/me/stream/{first['id']}", headers=auth).status_code == 404
    assert [p["message"] for p in client.get("/pantry/me", headers=auth).json["stream"]] == ["Milk"]


@pytest.mark.parametrize("message", ["", "   ", None, 5, "x" * 1001])
def test_bad_posts_are_rejected(client, sign_up, alerts, message):
    _, auth = sign_up()
    assert client.post("/pantry/me/stream", json={"message": message}, headers=auth).status_code == 400
    assert alerts == []


def test_pantries_cannot_touch_each_other(client, sign_up):
    _, one = sign_up("one")
    _, two = sign_up("two")
    post = client.post("/pantry/me/stream", json={"message": "From one"}, headers=one).json
    assert client.get("/pantry/me", headers=two).json["stream"] == []
    assert client.delete(f"/pantry/me/stream/{post['id']}", headers=two).status_code == 404
    assert len(client.get("/pantry/me", headers=one).json["stream"]) == 1


def test_edit_details_cannot_change_other_fields(app, client, sign_up):
    _, auth = sign_up()
    before = app.db["pantries"].find_one()
    body = {
        "name": "New name", "address": "1 Main St", "email": "a@b.c", "phone_number": "1",
        "password": "$2b$12$hacked", "username": "hacked", "stream": [],
    }
    assert client.put("/pantry/me", json=body, headers=auth).json["name"] == "New name"
    after = app.db["pantries"].find_one()
    assert after["password"] == before["password"] and after["username"] == before["username"]


def test_change_password(client, sign_up):
    _, auth = sign_up()
    url = "/pantry/me/password"
    wrong = {"current_password": "nope", "new_password": "a new password"}
    assert client.put(url, json=wrong, headers=auth).status_code == 400
    right = {"current_password": "correct horse", "new_password": "a new password"}
    assert client.put(url, json=right, headers=auth).status_code == 200
    login = {"username": "montgomery", "password": "a new password"}
    assert client.post("/pantry/login", json=login).status_code == 200


def test_public_list_has_no_private_fields(client, sign_up):
    sign_up()
    pantry = client.get("/pantry/").json["pantries"][0]
    assert not {"password", "username"} & pantry.keys()
    assert pantry["coordinates"] == {"latitude": 40.4269, "longitude": -74.6747}


def test_posts_from_before_2_0(app, client, sign_up):
    """Old posts get a UTC time, and an id so they can be deleted."""
    _, auth = sign_up()
    old = [{"date": "11/29/2026 02:32 PM", "message": "a"}, {"date": "someday", "message": "b"}]
    app.db["pantries"].update_one({}, {"$set": {"stream": old}})

    listed = client.get("/pantry/").json["pantries"][0]["stream"]
    assert [p["created_at"] for p in listed] == ["2026-11-29T14:32:00Z", None]

    mine = client.get("/pantry/me", headers=auth).json["stream"]
    assert client.delete(f"/pantry/me/stream/{mine[0]['id']}", headers=auth).status_code == 200
    assert [p["message"] for p in client.get("/pantry/me", headers=auth).json["stream"]] == ["a"]


def test_version_1_3_app_still_works(app, client, sign_up):
    sign_up()
    stock = [{"name": "Beans", "current": 3, "full": 10, "type": "Cans"}, {"name": "Rice", "current": 1, "full": 0, "type": "Dry"}]
    app.db["pantries"].update_one({}, {"$set": {"stock": stock}})
    listed = client.get("/pantry/").json
    assert listed["message"] and [i["ratio"] for i in listed["pantries"][0]["stock"]] == [0.3, 0]

    user = {
        "username": "pat", "password": "pw", "first_name": "P", "last_name": "T",
        "email": "p@t.org", "phone_number": "1",
    }
    assert client.post("/user/create", json=user).status_code == 201
    login = client.post("/auth/log_in", json={"username": "Pat", "password": "pw"})
    assert login.json["user_database"]["first_name"] == "P" and "password" not in login.json["user_database"]
    assert client.delete("/user/delete", json={"username": ".*"}).status_code == 404
    assert client.delete("/user/delete", json={"username": "pat"}).status_code == 200


def test_render_refuses_to_start_without_a_secret(monkeypatch):
    from app import create_app

    monkeypatch.setenv("JWT_SECRET_KEY", "")
    monkeypatch.setenv("RENDER", "true")
    with pytest.raises(RuntimeError):
        create_app()
