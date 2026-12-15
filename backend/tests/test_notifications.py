from tests.conftest import API


def mark_absent(client, professor_headers, course_id, student_id, *, session_date):
    session = client.post(
        f"{API}/attendance/sessions",
        headers=professor_headers,
        json={
            "course_id": course_id,
            "session_date": session_date,
            "start_time": "09:00:00",
        },
    ).json()
    client.post(f"{API}/attendance/sessions/{session['id']}/start", headers=professor_headers)
    return client.post(
        f"{API}/attendance/sessions/{session['id']}/records",
        headers=professor_headers,
        json={"student_id": student_id, "status": "ABSENT"},
    )


def test_notification_list_read_and_delete(
    client, professor_headers, student_headers, student, course, enrollment
):
    mark_absent(
        client, professor_headers, course.id, student.id, session_date="2026-08-01"
    )
    mark_absent(
        client, professor_headers, course.id, student.id, session_date="2026-08-02"
    )

    listing = client.get(f"{API}/notifications", headers=student_headers)
    assert listing.status_code == 200
    data = listing.json()
    assert data["total"] == 2
    assert all(item["is_read"] is False for item in data["items"])
    notification_id = data["items"][0]["id"]

    unread = client.get(f"{API}/notifications/unread", headers=student_headers)
    assert unread.status_code == 200
    assert unread.json()["total"] == 2

    count = client.get(f"{API}/notifications/unread/count", headers=student_headers)
    assert count.status_code == 200
    assert count.json()["unread_count"] == 2

    read = client.patch(
        f"{API}/notifications/{notification_id}/read", headers=student_headers
    )
    assert read.status_code == 200
    assert read.json()["is_read"] is True
    assert read.json()["read_at"] is not None

    count_after = client.get(
        f"{API}/notifications/unread/count", headers=student_headers
    )
    assert count_after.json()["unread_count"] == 1

    read_all = client.patch(f"{API}/notifications/read-all", headers=student_headers)
    assert read_all.status_code == 200
    assert "1 notifications" in read_all.json()["detail"]

    count_final = client.get(
        f"{API}/notifications/unread/count", headers=student_headers
    )
    assert count_final.json()["unread_count"] == 0

    deleted = client.delete(
        f"{API}/notifications/{notification_id}", headers=student_headers
    )
    assert deleted.status_code == 200

    remaining = client.get(f"{API}/notifications", headers=student_headers)
    assert remaining.json()["total"] == 1


def test_users_cannot_access_other_notifications(
    client,
    professor_headers,
    student_headers,
    other_student_headers,
    student,
    course,
    enrollment,
):
    mark_absent(
        client, professor_headers, course.id, student.id, session_date="2026-08-03"
    )
    listing = client.get(f"{API}/notifications", headers=student_headers).json()
    notification_id = listing["items"][0]["id"]

    read = client.patch(
        f"{API}/notifications/{notification_id}/read", headers=other_student_headers
    )
    assert read.status_code == 404

    delete = client.delete(
        f"{API}/notifications/{notification_id}", headers=other_student_headers
    )
    assert delete.status_code == 404

    other_list = client.get(f"{API}/notifications", headers=other_student_headers)
    assert other_list.json()["total"] == 0


def test_professor_receives_justification_notification(
    client, professor_headers, student_headers, student, course, enrollment
):
    session = client.post(
        f"{API}/attendance/sessions",
        headers=professor_headers,
        json={
            "course_id": course.id,
            "session_date": "2026-08-04",
            "start_time": "09:00:00",
        },
    ).json()
    client.post(f"{API}/attendance/sessions/{session['id']}/start", headers=professor_headers)
    record = client.post(
        f"{API}/attendance/sessions/{session['id']}/records",
        headers=professor_headers,
        json={"student_id": student.id, "status": "ABSENT"},
    ).json()

    claim = client.post(
        f"{API}/justifications",
        headers=student_headers,
        data={
            "attendance_record_id": str(record["id"]),
            "description": "I could not attend because of a medical appointment.",
        },
    )
    assert claim.status_code == 201

    notifications = client.get(f"{API}/notifications", headers=professor_headers)
    assert notifications.status_code == 200
    types = [item["type"] for item in notifications.json()["items"]]
    assert "JUSTIFICATION_SUBMITTED" in types


def test_notifications_require_pagination_bounds(client, student_headers):
    invalid = client.get(
        f"{API}/notifications", headers=student_headers, params={"size": 500}
    )
    assert invalid.status_code == 422
