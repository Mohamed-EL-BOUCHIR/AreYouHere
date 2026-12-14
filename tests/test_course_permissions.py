from tests.conftest import API


def course_payload(
    code: str,
    *,
    name: str = "New Course",
    professor_id: int | None = None,
) -> dict:
    payload = {"code": code, "name": name, "credits": 3}
    if professor_id is not None:
        payload["professor_id"] = professor_id
    return payload


def test_admin_can_create_course_with_professor(
    client, admin_headers, professor
):
    response = client.post(
        f"{API}/courses",
        headers=admin_headers,
        json=course_payload("ADM101", professor_id=professor.id),
    )
    assert response.status_code == 201, response.text
    data = response.json()
    assert data["professor_id"] == professor.id
    assert data["professor_name"] == "Professor One"


def test_professor_can_create_own_course(client, professor_headers, professor):
    response = client.post(
        f"{API}/courses",
        headers=professor_headers,
        json=course_payload("PRF101"),
    )
    assert response.status_code == 201, response.text
    assert response.json()["professor_id"] == professor.id

    with_own_id = client.post(
        f"{API}/courses",
        headers=professor_headers,
        json=course_payload("PRF102", professor_id=professor.id),
    )
    assert with_own_id.status_code == 201, with_own_id.text
    assert with_own_id.json()["professor_id"] == professor.id


def test_professor_cannot_create_course_for_another_professor(
    client, admin_headers, professor_headers, other_professor
):
    response = client.post(
        f"{API}/courses",
        headers=professor_headers,
        json=course_payload("SPOOF101", professor_id=other_professor.id),
    )
    assert response.status_code == 403

    listing = client.get(
        f"{API}/courses", headers=admin_headers, params={"search": "SPOOF101"}
    )
    assert listing.status_code == 200
    assert listing.json()["total"] == 0


def test_student_cannot_create_course(client, student_headers):
    response = client.post(
        f"{API}/courses",
        headers=student_headers,
        json=course_payload("STU101"),
    )
    assert response.status_code == 403


def test_professor_cannot_modify_another_professors_course(
    client, professor_headers, other_course
):
    response = client.patch(
        f"{API}/courses/{other_course.id}",
        headers=professor_headers,
        json={"name": "Hijacked"},
    )
    assert response.status_code == 403


def test_professor_cannot_delete_course(client, professor_headers, course):
    response = client.delete(f"{API}/courses/{course.id}", headers=professor_headers)
    assert response.status_code == 403


def test_professor_can_update_own_course_but_not_assignment(
    client, professor_headers, course, other_professor
):
    updated = client.patch(
        f"{API}/courses/{course.id}",
        headers=professor_headers,
        json={"name": "Updated Course", "credits": 5},
    )
    assert updated.status_code == 200, updated.text
    assert updated.json()["name"] == "Updated Course"
    assert updated.json()["credits"] == 5
    assert updated.json()["professor_id"] == course.professor_id

    assignment = client.patch(
        f"{API}/courses/{course.id}",
        headers=professor_headers,
        json={"professor_id": other_professor.id},
    )
    assert assignment.status_code == 403


def test_professor_can_read_own_roster_and_enrollments_only(
    client,
    professor_headers,
    course,
    other_course,
    enrollment,
):
    students = client.get(
        f"{API}/courses/{course.id}/students", headers=professor_headers
    )
    assert students.status_code == 200
    assert students.json()["total"] == 1

    enrollments = client.get(
        f"{API}/courses/{course.id}/enrollments", headers=professor_headers
    )
    assert enrollments.status_code == 200
    assert enrollments.json()["total"] == 1

    other_students = client.get(
        f"{API}/courses/{other_course.id}/students", headers=professor_headers
    )
    assert other_students.status_code == 403

    other_enrollments = client.get(
        f"{API}/courses/{other_course.id}/enrollments", headers=professor_headers
    )
    assert other_enrollments.status_code == 403


def test_student_has_no_course_management_access(
    client, student_headers, course
):
    assert (
        client.patch(
            f"{API}/courses/{course.id}",
            headers=student_headers,
            json={"name": "Nope"},
        ).status_code
        == 403
    )
    assert (
        client.delete(
            f"{API}/courses/{course.id}", headers=student_headers
        ).status_code
        == 403
    )
    assert (
        client.get(
            f"{API}/courses/{course.id}/students", headers=student_headers
        ).status_code
        == 403
    )
    assert (
        client.get(
            f"{API}/courses/{course.id}/enrollments", headers=student_headers
        ).status_code
        == 403
    )
    assert (
        client.post(
            f"{API}/courses/{course.id}/enrollments",
            headers=student_headers,
            json={"student_id": 1},
        ).status_code
        == 403
    )


def test_admin_keeps_full_course_administration_rights(
    client,
    admin_headers,
    professor,
    other_professor,
    student,
):
    created = client.post(
        f"{API}/courses",
        headers=admin_headers,
        json=course_payload("ADM201", professor_id=professor.id),
    )
    assert created.status_code == 201, created.text
    course = created.json()

    listing = client.get(f"{API}/courses", headers=admin_headers)
    assert listing.status_code == 200
    assert any(item["id"] == course["id"] for item in listing.json()["items"])

    detail = client.get(f"{API}/courses/{course['id']}", headers=admin_headers)
    assert detail.status_code == 200

    updated = client.patch(
        f"{API}/courses/{course['id']}",
        headers=admin_headers,
        json={"name": "Admin Updated", "professor_id": other_professor.id},
    )
    assert updated.status_code == 200, updated.text
    assert updated.json()["professor_id"] == other_professor.id

    reassigned = client.patch(
        f"{API}/courses/{course['id']}/professor",
        headers=admin_headers,
        json={"professor_id": professor.id},
    )
    assert reassigned.status_code == 200
    assert reassigned.json()["professor_id"] == professor.id

    enrolled = client.post(
        f"{API}/courses/{course['id']}/enrollments",
        headers=admin_headers,
        json={"student_id": student.id},
    )
    assert enrolled.status_code == 201, enrolled.text

    roster = client.get(
        f"{API}/courses/{course['id']}/students", headers=admin_headers
    )
    assert roster.status_code == 200
    assert roster.json()["total"] == 1

    enrollments = client.get(
        f"{API}/courses/{course['id']}/enrollments", headers=admin_headers
    )
    assert enrollments.status_code == 200
    assert enrollments.json()["total"] == 1

    removed = client.delete(
        f"{API}/courses/{course['id']}/enrollments/{student.id}",
        headers=admin_headers,
    )
    assert removed.status_code == 200

    deleted = client.delete(
        f"{API}/courses/{course['id']}", headers=admin_headers
    )
    assert deleted.status_code == 200
