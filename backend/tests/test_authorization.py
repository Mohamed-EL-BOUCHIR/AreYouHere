from tests.conftest import API


def test_anonymous_access_is_rejected(client):
    assert client.get(f"{API}/admin/dashboard").status_code == 401
    assert client.get(f"{API}/admin/users").status_code == 401
    assert client.get(f"{API}/attendance/me").status_code == 401
    assert client.get(f"{API}/notifications").status_code == 401


def test_student_cannot_access_admin_endpoints(client, student_headers):
    assert client.get(f"{API}/admin/dashboard", headers=student_headers).status_code == 403
    assert client.get(f"{API}/admin/users", headers=student_headers).status_code == 403
    assert client.get(f"{API}/courses", headers=student_headers).status_code == 403


def test_student_cannot_create_academic_data(client, student_headers):
    course_payload = {"code": "NEW101", "name": "New Course", "credits": 3}
    assert (
        client.post(
            f"{API}/courses", headers=student_headers, json=course_payload
        ).status_code
        == 403
    )
    assert (
        client.post(
            f"{API}/attendance/sessions",
            headers=student_headers,
            json={
                "course_id": 1,
                "session_date": "2026-01-01",
                "start_time": "09:00:00",
            },
        ).status_code
        == 403
    )


def test_professor_cannot_access_admin_endpoints(client, professor_headers):
    assert (
        client.get(f"{API}/admin/dashboard", headers=professor_headers).status_code
        == 403
    )
    assert (
        client.get(f"{API}/admin/users", headers=professor_headers).status_code == 403
    )
    assert (
        client.post(
            f"{API}/admin/users",
            headers=professor_headers,
            data={
                "role": "student",
                "email": "new@example.com",
                "password": "Password123!",
                "first_name": "New",
                "last_name": "Student",
                "student_number": "STU-100",
            },
            files={"photo": ("photo.jpg", b"\xff\xd8\xff\x00\xff\xd9", "image/jpeg")},
        ).status_code
        == 403
    )


def test_professor_cannot_manage_unassigned_course(
    client, professor_headers, other_course
):
    response = client.get(f"{API}/courses/{other_course.id}", headers=professor_headers)
    assert response.status_code == 403

    students = client.get(
        f"{API}/courses/{other_course.id}/students", headers=professor_headers
    )
    assert students.status_code == 403

    session = client.post(
        f"{API}/attendance/sessions",
        headers=professor_headers,
        json={
            "course_id": other_course.id,
            "session_date": "2026-02-01",
            "start_time": "10:00:00",
        },
    )
    assert session.status_code == 403


def test_student_can_only_access_enrolled_course(
    client, student_headers, course, other_course, enrollment
):
    own = client.get(f"{API}/courses/{course.id}", headers=student_headers)
    assert own.status_code == 200

    forbidden = client.get(f"{API}/courses/{other_course.id}", headers=student_headers)
    assert forbidden.status_code == 403


def test_student_can_only_read_own_student_profile(
    client, student_headers, student, other_student
):
    me = client.get(f"{API}/students/me", headers=student_headers)
    assert me.status_code == 200
    assert me.json()["student_number"] == student.student_number

    other = client.get(f"{API}/students/{other_student.id}", headers=student_headers)
    assert other.status_code == 404


def test_student_cannot_review_justifications(client, student_headers):
    response = client.get(f"{API}/justifications", headers=student_headers)
    assert response.status_code == 403


def test_admin_can_access_admin_endpoints(client, admin_headers):
    assert client.get(f"{API}/admin/dashboard", headers=admin_headers).status_code == 200
    assert client.get(f"{API}/admin/users", headers=admin_headers).status_code == 200
