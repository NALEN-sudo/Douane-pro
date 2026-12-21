"""Authentification, sessions, limitation des tentatives, rôles."""
from sqlalchemy import select

from tests.conftest import grant, login


def test_register_login_me(client, new_user):
    email, pw = new_user
    tok = login(client, email, pw)
    assert tok["token_type"] == "bearer" and tok["expires_in"] == 15 * 60
    me = client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {tok['access_token']}"})
    assert me.status_code == 200
    body = me.json()
    assert body["email"] == email and body["roles"] == ["utilisateur"]
    assert "legal.read" in body["permissions"] and "audit.read" not in body["permissions"]


def test_password_stored_with_argon2id(client, new_user, db):
    from app.models import User
    u = db.scalar(select(User).where(User.email == new_user[0]))
    assert u.password_hash.startswith("$argon2id$")
    assert new_user[1] not in u.password_hash


def test_register_rejects_weak_password_and_duplicate(client, new_user):
    r = client.post("/api/v1/auth/register", json={"email": "faible@exemple.gn", "full_name": "X Y", "password": "court"})
    assert r.status_code == 422 and r.json()["error"]["code"] == "validation_error"
    r = client.post("/api/v1/auth/register", json={"email": "faible@exemple.gn", "full_name": "X Y", "password": "sansmajuscule1"})
    assert r.status_code == 422
    r = client.post("/api/v1/auth/register", json={"email": new_user[0].upper(), "full_name": "Autre", "password": "MotDePasse2026"})
    assert r.status_code == 409 and r.json()["error"]["code"] == "email_taken"


def test_wrong_password_same_message_as_unknown_account(client, new_user):
    a = client.post("/api/v1/auth/login", json={"email": new_user[0], "password": "Mauvais2026x"})
    b = client.post("/api/v1/auth/login", json={"email": "inconnu@exemple.gn", "password": "Mauvais2026x"})
    assert a.status_code == b.status_code == 401
    assert a.json() == b.json()


def test_login_throttled_after_repeated_failures(client, new_user):
    email, pw = new_user
    for _ in range(5):
        assert client.post("/api/v1/auth/login", json={"email": email, "password": "Mauvais2026x"}).status_code == 401
    r = client.post("/api/v1/auth/login", json={"email": email, "password": pw})
    assert r.status_code == 429 and r.json()["error"]["code"] == "too_many_attempts"
    assert "Retry-After" in r.headers


def test_refresh_rotation_and_reuse_detection(client, new_user):
    tok = login(client, *new_user)
    r1 = client.post("/api/v1/auth/refresh", json={"refresh_token": tok["refresh_token"]})
    assert r1.status_code == 200
    new = r1.json()
    assert new["refresh_token"] != tok["refresh_token"]
    # Réutiliser l'ancien jeton : refus et révocation de toute la famille
    r2 = client.post("/api/v1/auth/refresh", json={"refresh_token": tok["refresh_token"]})
    assert r2.status_code == 401
    r3 = client.post("/api/v1/auth/refresh", json={"refresh_token": new["refresh_token"]})
    assert r3.status_code == 401


def test_logout_revokes_session(client, new_user):
    tok = login(client, *new_user)
    h = {"Authorization": f"Bearer {tok['access_token']}"}
    assert client.post("/api/v1/auth/logout", json={"refresh_token": tok["refresh_token"]}, headers=h).status_code == 204
    assert client.post("/api/v1/auth/refresh", json={"refresh_token": tok["refresh_token"]}).status_code == 401


def test_invalid_or_tampered_token_rejected(client, new_user):
    tok = login(client, *new_user)
    bad = tok["access_token"][:-3] + ("aaa" if not tok["access_token"].endswith("aaa") else "bbb")
    r = client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {bad}"})
    assert r.status_code == 401 and r.json()["error"]["code"] == "invalid_token"
    assert client.get("/api/v1/auth/me").status_code == 401


def test_rbac_audit_logs(client, new_user):
    email, pw = new_user
    h = {"Authorization": f"Bearer {login(client, email, pw)['access_token']}"}
    r = client.get("/api/v1/admin/audit-logs", headers=h)
    assert r.status_code == 403 and r.json()["error"]["details"]["permission"] == "audit.read"
    assert client.get("/api/v1/admin/audit-logs").status_code == 401
    grant(email, "admin")
    h = {"Authorization": f"Bearer {login(client, email, pw)['access_token']}"}
    r = client.get("/api/v1/admin/audit-logs", params={"action": "auth.register"}, headers=h)
    assert r.status_code == 200 and r.json()["total"] >= 1
    assert all(i["action"] == "auth.register" for i in r.json()["items"])


def test_role_matrix_matches_specification(db):
    """Les huit profils du §14 existent ; édition, validation et publication sont séparées."""
    from app.models import Role
    roles = {r.code: {p.code for p in r.permissions} for r in db.scalars(select(Role))}
    assert set(roles) == {"visiteur", "utilisateur", "agent", "formateur", "editeur", "expert", "admin", "superadmin"}
    assert "legal.validate" not in roles["editeur"] and "legal.publish" not in roles["editeur"]
    assert "legal.edit" not in roles["expert"] and "legal.publish" not in roles["expert"]
    assert roles["visiteur"] == {"legal.read"}
