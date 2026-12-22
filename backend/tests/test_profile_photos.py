from tests.conftest import API, JPEG_PHOTO, create_account


def test_user_can_download_own_profile_photo(client, admin_headers, auth):
    created = create_account(
        client,
        admin_headers,
        role="student",
        email="photo.student@example.com",
        first_name="Photo",
        last_name="Student",
        student_number="STU-PHOTO",
    )
    assert created.status_code == 201, created.text
    headers = auth("photo.student@example.com")

    response = client.get(f"{API}/auth/me/photo", headers=headers)

    assert response.status_code == 200
    assert response.content == JPEG_PHOTO
    assert response.headers["content-type"].startswith("image/jpeg")


def test_user_without_photo_gets_404(client, admin_headers, auth):
    created = create_account(
        client,
        admin_headers,
        role="professor",
        email="no.photo.professor@example.com",
        first_name="No",
        last_name="Photo",
        photo=None,
        employee_number="EMP-NOPHOTO",
    )
    assert created.status_code == 201, created.text
    headers = auth("no.photo.professor@example.com")

    response = client.get(f"{API}/auth/me/photo", headers=headers)

    assert response.status_code == 404
    assert "photo" in response.json()["detail"].lower()


def test_admin_can_download_account_photo(client, admin_headers, auth):
    created = create_account(
        client,
        admin_headers,
        role="student",
        email="admin.photo@example.com",
        first_name="Admin",
        last_name="Photo",
        student_number="STU-ADMINPHOTO",
    )
    assert created.status_code == 201, created.text
    user_id = created.json()["id"]

    response = client.get(
        f"{API}/admin/users/{user_id}/photo", headers=admin_headers
    )

    assert response.status_code == 200
    assert response.content == JPEG_PHOTO


def test_student_cannot_download_other_account_photo(
    client, admin_headers, auth, student
):
    created = create_account(
        client,
        admin_headers,
        role="student",
        email="other.photo@example.com",
        first_name="Other",
        last_name="Photo",
        student_number="STU-OTHERPHOTO",
    )
    assert created.status_code == 201, created.text
    user_id = created.json()["id"]
    headers = auth("student@example.com")

    response = client.get(
        f"{API}/admin/users/{user_id}/photo", headers=headers
    )

    assert response.status_code == 403
