from tests.conftest import API, DEFAULT_PASSWORD, JPEG_PHOTO, create_account


def test_admin_creates_student_account(client, admin_headers, login):
    response = create_account(
        client,
        admin_headers,
        role="student",
        email="new.student@example.com",
        first_name="New",
        last_name="Student",
        student_number="STU-100",
    )
    assert response.status_code == 201, response.text
    data = response.json()
    assert data["student"]["student_number"] == "STU-100"
    assert data["email"] == "new.student@example.com"
    assert data["full_name"] == "New Student"
    assert data["role"] == "STUDENT"
    assert data["photo_path"].startswith("users/students/")

    tokens = login("new.student@example.com")
    assert tokens["access_token"]


def test_admin_creates_professor_account_without_photo(client, admin_headers, login):
    response = create_account(
        client,
        admin_headers,
        role="professor",
        email="new.professor@example.com",
        first_name="New",
        last_name="Professor",
        photo=None,
        employee_number="EMP-100",
        department="Physics",
    )
    assert response.status_code == 201, response.text
    data = response.json()
    assert data["professor"]["employee_number"] == "EMP-100"
    assert data["professor"]["department"] == "Physics"
    assert data["role"] == "PROFESSOR"
    assert data["photo_path"] is None
    assert login("new.professor@example.com")["access_token"]


def test_admin_creates_professor_account_with_photo(client, admin_headers):
    response = create_account(
        client,
        admin_headers,
        role="professor",
        email="prof.photo@example.com",
        first_name="Photo",
        last_name="Professor",
        employee_number="EMP-PHOTO",
    )
    assert response.status_code == 201, response.text
    assert response.json()["photo_path"].startswith("users/professors/")


def test_duplicate_accounts_are_rejected(client, admin_headers, student, professor):
    duplicate_email = create_account(
        client,
        admin_headers,
        role="student",
        email="student@example.com",
        first_name="Dup",
        last_name="Student",
        student_number="STU-999",
    )
    assert duplicate_email.status_code == 409

    duplicate_number = create_account(
        client,
        admin_headers,
        role="student",
        email="unique@example.com",
        first_name="Dup",
        last_name="Number",
        student_number=student.student_number,
    )
    assert duplicate_number.status_code == 409

    duplicate_employee = create_account(
        client,
        admin_headers,
        role="professor",
        email="unique.professor@example.com",
        first_name="Dup",
        last_name="Employee",
        employee_number="EMP-001",
    )
    assert duplicate_employee.status_code == 409


def test_admin_lists_filters_and_searches_accounts(client, admin_headers, student, professor):
    for index in range(3):
        response = create_account(
            client,
            admin_headers,
            role="student",
            email=f"search{index}@example.com",
            first_name="Searchable",
            last_name=str(index),
            student_number=f"STU-20{index}",
        )
        assert response.status_code == 201, response.text

    response = client.get(
        f"{API}/admin/users",
        headers=admin_headers,
        params={"role": "STUDENT", "search": "Searchable", "page": 1, "size": 2},
    )
    assert response.status_code == 200
    data = response.json()
    assert data["total"] == 3
    assert data["pages"] == 2
    assert len(data["items"]) == 2
    assert all(item["role"] == "STUDENT" for item in data["items"])
    assert all(item["student"] is not None for item in data["items"])

    invalid = client.get(
        f"{API}/admin/users", headers=admin_headers, params={"role": "UNKNOWN"}
    )
    assert invalid.status_code == 422

    invalid_page = client.get(
        f"{API}/admin/users", headers=admin_headers, params={"page": 0}
    )
    assert invalid_page.status_code == 422


def test_admin_updates_and_deactivates_account(client, admin_headers, student, login):
    response = client.patch(
        f"{API}/admin/users/{student.user_id}",
        headers=admin_headers,
        data={"first_name": "Updated", "last_name": "Name"},
    )
    assert response.status_code == 200, response.text
    assert response.json()["first_name"] == "Updated"
    assert response.json()["full_name"] == "Updated Name"

    deactivate = client.post(
        f"{API}/admin/users/{student.user_id}/deactivate", headers=admin_headers
    )
    assert deactivate.status_code == 200
    assert deactivate.json()["is_active"] is False

    login_attempt = client.post(
        f"{API}/auth/login",
        json={"email": "student@example.com", "password": DEFAULT_PASSWORD},
    )
    assert login_attempt.status_code == 401

    activate = client.post(
        f"{API}/admin/users/{student.user_id}/activate", headers=admin_headers
    )
    assert activate.status_code == 200
    assert activate.json()["is_active"] is True
    assert login("student@example.com")["access_token"]


def test_admin_cannot_deactivate_self(client, admin, admin_headers):
    response = client.post(
        f"{API}/admin/users/{admin.id}/deactivate", headers=admin_headers
    )
    assert response.status_code == 400


def test_update_student_profile(client, admin_headers, student):
    group = client.post(
        f"{API}/admin/groups",
        headers=admin_headers,
        json={"name": "Group A", "description": "First group"},
    ).json()
    response = client.patch(
        f"{API}/admin/users/{student.user_id}",
        headers=admin_headers,
        data={"academic_group_id": group["id"], "student_number": "STU-001-B"},
    )
    assert response.status_code == 200, response.text
    data = response.json()
    assert data["student"]["student_number"] == "STU-001-B"
    assert data["student"]["academic_group"]["name"] == "Group A"


def test_admin_deletes_account_without_history(client, admin_headers):
    created = create_account(
        client,
        admin_headers,
        role="student",
        email="delete.me@example.com",
        first_name="Delete",
        last_name="Me",
        student_number="STU-DEL",
    )
    assert created.status_code == 201, created.text
    response = client.delete(
        f"{API}/admin/users/{created.json()['id']}", headers=admin_headers
    )
    assert response.status_code == 200

    login_attempt = client.post(
        f"{API}/auth/login",
        json={"email": "delete.me@example.com", "password": DEFAULT_PASSWORD},
    )
    assert login_attempt.status_code == 401


def test_admin_cannot_delete_student_with_history(
    client, admin_headers, student, course, enrollment
):
    response = client.delete(
        f"{API}/admin/users/{student.user_id}", headers=admin_headers
    )
    assert response.status_code == 409


def test_admin_cannot_delete_self(client, admin, admin_headers):
    response = client.delete(f"{API}/admin/users/{admin.id}", headers=admin_headers)
    assert response.status_code == 400


def test_group_crud_and_student_assignment(client, admin_headers, student):
    created = client.post(
        f"{API}/admin/groups", headers=admin_headers, json={"name": "Group B"}
    )
    assert created.status_code == 201
    group = created.json()

    duplicate = client.post(
        f"{API}/admin/groups", headers=admin_headers, json={"name": "Group B"}
    )
    assert duplicate.status_code == 409

    updated = client.patch(
        f"{API}/admin/groups/{group['id']}",
        headers=admin_headers,
        json={"description": "Updated description"},
    )
    assert updated.status_code == 200
    assert updated.json()["description"] == "Updated description"

    assigned = client.patch(
        f"{API}/admin/users/{student.user_id}",
        headers=admin_headers,
        data={"academic_group_id": group["id"]},
    )
    assert assigned.status_code == 200, assigned.text

    students = client.get(
        f"{API}/admin/groups/{group['id']}/students", headers=admin_headers
    )
    assert students.status_code == 200
    assert students.json()["total"] == 1

    deleted = client.delete(
        f"{API}/admin/groups/{group['id']}", headers=admin_headers
    )
    assert deleted.status_code == 200

    profile = client.get(f"{API}/admin/users/{student.user_id}", headers=admin_headers)
    assert profile.json()["student"]["academic_group"] is None


def test_course_crud_assignment_and_enrollment(
    client, admin_headers, professor, other_professor, student, course
):
    duplicate = client.post(
        f"{API}/courses",
        headers=admin_headers,
        json={"code": course.code, "name": "Duplicate", "credits": 3},
    )
    assert duplicate.status_code == 409

    created = client.post(
        f"{API}/courses",
        headers=admin_headers,
        json={
            "code": "PHY101",
            "name": "Physics",
            "credits": 4,
            "professor_id": professor.id,
        },
    )
    assert created.status_code == 201
    new_course = created.json()
    assert new_course["professor_name"] == "Professor One"

    reassigned = client.patch(
        f"{API}/courses/{new_course['id']}/professor",
        headers=admin_headers,
        json={"professor_id": other_professor.id},
    )
    assert reassigned.status_code == 200
    assert reassigned.json()["professor_id"] == other_professor.id

    unassigned = client.patch(
        f"{API}/courses/{new_course['id']}/professor",
        headers=admin_headers,
        json={"professor_id": None},
    )
    assert unassigned.status_code == 200
    assert unassigned.json()["professor_id"] is None

    enrolled = client.post(
        f"{API}/courses/{new_course['id']}/enrollments",
        headers=admin_headers,
        json={"student_id": student.id},
    )
    assert enrolled.status_code == 201

    duplicate_enrollment = client.post(
        f"{API}/courses/{new_course['id']}/enrollments",
        headers=admin_headers,
        json={"student_id": student.id},
    )
    assert duplicate_enrollment.status_code == 409

    roster = client.get(
        f"{API}/courses/{new_course['id']}/students", headers=admin_headers
    )
    assert roster.status_code == 200
    assert roster.json()["total"] == 1

    enrollments = client.get(
        f"{API}/courses/{new_course['id']}/enrollments", headers=admin_headers
    )
    assert enrollments.status_code == 200
    assert enrollments.json()["total"] == 1

    removed = client.delete(
        f"{API}/courses/{new_course['id']}/enrollments/{student.id}",
        headers=admin_headers,
    )
    assert removed.status_code == 200


def test_course_with_sessions_cannot_be_deleted(
    client, admin_headers, professor_headers, course
):
    session = client.post(
        f"{API}/attendance/sessions",
        headers=professor_headers,
        json={
            "course_id": course.id,
            "session_date": "2026-03-01",
            "start_time": "09:00:00",
        },
    )
    assert session.status_code == 201

    response = client.delete(f"{API}/courses/{course.id}", headers=admin_headers)
    assert response.status_code == 409


def test_dashboard_statistics(client, admin_headers, student, professor, course):
    response = client.get(f"{API}/admin/dashboard", headers=admin_headers)
    assert response.status_code == 200
    data = response.json()
    assert data["total_students"] == 1
    assert data["total_professors"] == 1
    assert data["total_courses"] == 1
    assert data["total_attendance_records"] == 0
    assert data["attendance_rate"] == 0.0
    assert data["absence_rate"] == 0.0


def test_admin_replaces_photo_and_removes_old_file(
    client, admin_headers, student
):
    from app.core.config import settings

    old_photo = student.user.photo_path
    assert old_photo is None

    response = client.patch(
        f"{API}/admin/users/{student.user_id}",
        headers=admin_headers,
        data={"first_name": "Photo"},
        files={"photo": ("new.jpg", JPEG_PHOTO, "image/jpeg")},
    )
    assert response.status_code == 200, response.text
    first_path = response.json()["photo_path"]
    assert first_path.startswith("users/students/")
    assert (settings.upload_path / first_path).is_file()

    response = client.patch(
        f"{API}/admin/users/{student.user_id}",
        headers=admin_headers,
        data={"first_name": "Photo"},
        files={"photo": ("newer.jpg", JPEG_PHOTO, "image/jpeg")},
    )
    assert response.status_code == 200, response.text
    second_path = response.json()["photo_path"]
    assert second_path != first_path
    assert (settings.upload_path / second_path).is_file()
    assert not (settings.upload_path / first_path).is_file()
