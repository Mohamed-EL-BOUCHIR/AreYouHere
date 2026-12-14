from tests.conftest import API, DEFAULT_PASSWORD


def test_login_returns_tokens_and_current_user(client, student, login):
    tokens = login("student@example.com")
    assert tokens["token_type"] == "bearer"
    assert tokens["access_token"]
    assert tokens["refresh_token"]
    assert tokens["expires_in"] > 0

    response = client.get(
        f"{API}/auth/me",
        headers={"Authorization": f"Bearer {tokens['access_token']}"},
    )
    assert response.status_code == 200
    data = response.json()
    assert data["email"] == "student@example.com"
    assert data["role"] == "STUDENT"
    assert "hashed_password" not in data
    assert "password" not in data


def test_login_rejects_invalid_password(client, student):
    response = client.post(
        f"{API}/auth/login",
        json={"email": "student@example.com", "password": "wrong-password"},
    )
    assert response.status_code == 401
    assert response.json()["detail"] == "Invalid email or password"


def test_inactive_user_cannot_log_in(client, inactive_user):
    response = client.post(
        f"{API}/auth/login",
        json={"email": "inactive@example.com", "password": DEFAULT_PASSWORD},
    )
    assert response.status_code == 401
    assert response.json()["detail"] == "Account is inactive"


def test_refresh_token_rotation(client, student, login):
    tokens = login("student@example.com")
    response = client.post(
        f"{API}/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
    )
    assert response.status_code == 200
    new_tokens = response.json()
    assert new_tokens["refresh_token"] != tokens["refresh_token"]

    reused = client.post(
        f"{API}/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
    )
    assert reused.status_code == 401

    me = client.get(
        f"{API}/auth/me",
        headers={"Authorization": f"Bearer {new_tokens['access_token']}"},
    )
    assert me.status_code == 200


def test_logout_revokes_access_and_refresh_tokens(client, student, login):
    tokens = login("student@example.com")
    headers = {"Authorization": f"Bearer {tokens['access_token']}"}
    response = client.post(
        f"{API}/auth/logout",
        headers=headers,
        json={"refresh_token": tokens["refresh_token"]},
    )
    assert response.status_code == 200

    me = client.get(f"{API}/auth/me", headers=headers)
    assert me.status_code == 401
    assert me.json()["detail"] == "Token has been revoked"

    refreshed = client.post(
        f"{API}/auth/refresh", json={"refresh_token": tokens["refresh_token"]}
    )
    assert refreshed.status_code == 401


def test_change_password_revokes_sessions(client, student, login):
    tokens = login("student@example.com")
    headers = {"Authorization": f"Bearer {tokens['access_token']}"}
    response = client.post(
        f"{API}/auth/change-password",
        headers=headers,
        json={
            "current_password": DEFAULT_PASSWORD,
            "new_password": "NewPassword123!",
        },
    )
    assert response.status_code == 200

    me = client.get(f"{API}/auth/me", headers=headers)
    assert me.status_code == 401

    old_login = client.post(
        f"{API}/auth/login",
        json={"email": "student@example.com", "password": DEFAULT_PASSWORD},
    )
    assert old_login.status_code == 401

    new_login = client.post(
        f"{API}/auth/login",
        json={"email": "student@example.com", "password": "NewPassword123!"},
    )
    assert new_login.status_code == 200


def test_change_password_requires_correct_current_password(client, student, login):
    tokens = login("student@example.com")
    response = client.post(
        f"{API}/auth/change-password",
        headers={"Authorization": f"Bearer {tokens['access_token']}"},
        json={
            "current_password": "WrongPassword123!",
            "new_password": "NewPassword123!",
        },
    )
    assert response.status_code == 400


def test_missing_and_invalid_tokens_are_rejected(client, student):
    missing = client.get(f"{API}/auth/me")
    assert missing.status_code == 401

    invalid = client.get(
        f"{API}/auth/me", headers={"Authorization": "Bearer not-a-jwt"}
    )
    assert invalid.status_code == 401

    wrong_scheme = client.get(
        f"{API}/auth/me", headers={"Authorization": "Basic abc"}
    )
    assert wrong_scheme.status_code == 401


def test_invalid_login_input_is_rejected(client):
    response = client.post(
        f"{API}/auth/login", json={"email": "not-an-email", "password": "x"}
    )
    assert response.status_code == 422


def test_change_password_validates_new_password_length(client, student, login):
    tokens = login("student@example.com")
    response = client.post(
        f"{API}/auth/change-password",
        headers={"Authorization": f"Bearer {tokens['access_token']}"},
        json={"current_password": DEFAULT_PASSWORD, "new_password": "short"},
    )
    assert response.status_code == 422
