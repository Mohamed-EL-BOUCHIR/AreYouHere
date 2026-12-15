from app.core.config import settings
from tests.conftest import (
    API,
    DEFAULT_PASSWORD,
    JPEG_PHOTO,
    PNG_PHOTO,
    create_account,
)


def test_student_creation_requires_photo(client, admin_headers):
    response = create_account(
        client,
        admin_headers,
        role="student",
        email="no.photo@example.com",
        first_name="No",
        last_name="Photo",
        photo=None,
        student_number="STU-NOPHOTO",
    )
    assert response.status_code == 400
    assert "photo" in response.json()["detail"].lower()

    login_attempt = client.post(
        f"{API}/auth/login",
        json={"email": "no.photo@example.com", "password": DEFAULT_PASSWORD},
    )
    assert login_attempt.status_code == 401


def test_student_and_professor_cannot_create_accounts(
    client, professor_headers, student_headers
):
    payload = {
        "role": "student",
        "email": "forbidden@example.com",
        "password": DEFAULT_PASSWORD,
        "first_name": "Forbidden",
        "last_name": "Account",
        "student_number": "STU-X",
    }
    files = {"photo": ("photo.jpg", JPEG_PHOTO, "image/jpeg")}

    assert (
        client.post(
            f"{API}/admin/users", headers=professor_headers, data=payload, files=files
        ).status_code
        == 403
    )
    assert (
        client.post(
            f"{API}/admin/users", headers=student_headers, data=payload, files=files
        ).status_code
        == 403
    )


def test_anonymous_user_cannot_modify_accounts(client, student):
    assert (
        client.patch(
            f"{API}/admin/users/{student.user_id}", data={"first_name": "Hacker"}
        ).status_code
        == 401
    )
    assert client.delete(f"{API}/admin/users/{student.user_id}").status_code == 401
    assert (
        client.post(f"{API}/admin/users/{student.user_id}/activate").status_code == 401
    )


def test_oversized_photo_is_rejected(client, admin_headers):
    oversized = b"\xff\xd8\xff" + b"0" * (settings.MAX_PHOTO_SIZE + 1) + b"\xff\xd9"
    response = create_account(
        client,
        admin_headers,
        role="student",
        email="huge.photo@example.com",
        first_name="Huge",
        last_name="Photo",
        photo=oversized,
        student_number="STU-HUGE",
    )
    assert response.status_code == 413


def test_unsupported_and_fake_photo_formats_are_rejected(client, admin_headers):
    unsupported = create_account(
        client,
        admin_headers,
        role="student",
        email="bad.format@example.com",
        first_name="Bad",
        last_name="Format",
        photo=b"plain text pretending to be an image",
        photo_name="notes.txt",
        photo_type="text/plain",
        student_number="STU-BAD1",
    )
    assert unsupported.status_code == 415

    fake_extension = create_account(
        client,
        admin_headers,
        role="student",
        email="fake.jpg@example.com",
        first_name="Fake",
        last_name="Extension",
        photo=b"plain text pretending to be a jpeg",
        photo_name="looks-valid.jpg",
        photo_type="image/jpeg",
        student_number="STU-BAD2",
    )
    assert fake_extension.status_code == 415


def test_valid_png_photo_is_accepted(client, admin_headers):
    response = create_account(
        client,
        admin_headers,
        role="student",
        email="png.photo@example.com",
        first_name="Png",
        last_name="Photo",
        photo=PNG_PHOTO,
        photo_name="photo.png",
        photo_type="image/png",
        student_number="STU-PNG",
    )
    assert response.status_code == 201, response.text
    path = response.json()["photo_path"]
    assert path.startswith("users/students/")
    assert path.endswith(".png")
    assert (settings.upload_path / path).is_file()


def test_admin_role_cannot_be_created(client, admin_headers):
    response = client.post(
        f"{API}/admin/users",
        headers=admin_headers,
        data={
            "role": "admin",
            "email": "evil.admin@example.com",
            "password": DEFAULT_PASSWORD,
            "first_name": "Evil",
            "last_name": "Admin",
        },
    )
    assert response.status_code == 422


def test_role_specific_numbers_are_required(client, admin_headers):
    student_missing = create_account(
        client,
        admin_headers,
        role="student",
        email="missing.number@example.com",
        first_name="Missing",
        last_name="Number",
    )
    assert student_missing.status_code == 422

    professor_missing = create_account(
        client,
        admin_headers,
        role="professor",
        email="missing.employee@example.com",
        first_name="Missing",
        last_name="Employee",
        photo=None,
    )
    assert professor_missing.status_code == 422


def test_role_is_immutable_when_updating_account(client, admin_headers):
    created = create_account(
        client,
        admin_headers,
        role="student",
        email="immutable@example.com",
        first_name="Role",
        last_name="Immutable",
        student_number="STU-IMM",
    )
    assert created.status_code == 201, created.text
    user_id = created.json()["id"]

    response = client.patch(
        f"{API}/admin/users/{user_id}",
        headers=admin_headers,
        data={"role": "professor", "first_name": "Still"},
    )
    assert response.status_code == 200, response.text
    assert response.json()["role"] == "STUDENT"
    assert response.json()["student"] is not None
    assert response.json()["professor"] is None


def test_student_photo_cannot_be_removed(client, admin_headers):
    created = create_account(
        client,
        admin_headers,
        role="student",
        email="keep.photo@example.com",
        first_name="Keep",
        last_name="Photo",
        student_number="STU-KEEP",
    )
    assert created.status_code == 201, created.text
    user_id = created.json()["id"]
    photo_path = created.json()["photo_path"]

    response = client.patch(
        f"{API}/admin/users/{user_id}",
        headers=admin_headers,
        data={"remove_photo": "true"},
    )
    assert response.status_code == 400

    detail = client.get(f"{API}/admin/users/{user_id}", headers=admin_headers)
    assert detail.json()["photo_path"] == photo_path
    assert (settings.upload_path / photo_path).is_file()


def test_professor_photo_can_be_removed(client, admin_headers):
    created = create_account(
        client,
        admin_headers,
        role="professor",
        email="remove.photo@example.com",
        first_name="Remove",
        last_name="Photo",
        employee_number="EMP-REMOVE",
    )
    assert created.status_code == 201, created.text
    user_id = created.json()["id"]
    photo_path = created.json()["photo_path"]

    response = client.patch(
        f"{API}/admin/users/{user_id}",
        headers=admin_headers,
        data={"remove_photo": "true"},
    )
    assert response.status_code == 200, response.text
    assert response.json()["photo_path"] is None
    assert not (settings.upload_path / photo_path).is_file()


def test_old_admin_routes_are_removed(client, admin_headers):
    assert client.get(f"{API}/students", headers=admin_headers).status_code == 404
    assert client.get(f"{API}/professors", headers=admin_headers).status_code == 404
    assert (
        client.post(
            f"{API}/students",
            headers=admin_headers,
            json={
                "email": "old.route@example.com",
                "password": DEFAULT_PASSWORD,
                "first_name": "Old",
                "last_name": "Route",
                "student_number": "STU-OLD",
            },
        ).status_code
        == 404
    )
    assert (
        client.post(
            f"{API}/professors",
            headers=admin_headers,
            json={
                "email": "old.prof@example.com",
                "password": DEFAULT_PASSWORD,
                "first_name": "Old",
                "last_name": "Prof",
                "employee_number": "EMP-OLD",
            },
        ).status_code
        == 404
    )
