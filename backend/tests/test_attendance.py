from tests.conftest import API


def create_session(
    client,
    headers,
    course_id,
    *,
    session_date="2026-05-01",
    start_time="09:00:00",
    end_time=None,
):
    return client.post(
        f"{API}/attendance/sessions",
        headers=headers,
        json={
            "course_id": course_id,
            "session_date": session_date,
            "start_time": start_time,
            "end_time": end_time,
        },
    )


def start_session(client, headers, session_id):
    response = client.post(
        f"{API}/attendance/sessions/{session_id}/start", headers=headers
    )
    assert response.status_code == 200, response.text
    return response.json()


def mark(client, headers, session_id, student_id, status="PRESENT", note=None):
    return client.post(
        f"{API}/attendance/sessions/{session_id}/records",
        headers=headers,
        json={"student_id": student_id, "status": status, "note": note},
    )


def test_professor_session_lifecycle_and_manual_marking(
    client,
    professor_headers,
    student,
    other_student,
    course,
    enrollment,
    other_enrollment,
):
    created = create_session(client, professor_headers, course.id)
    assert created.status_code == 201, created.text
    session = created.json()
    assert session["status"] == "SCHEDULED"
    assert session["course_code"] == "CS101"

    duplicate = create_session(client, professor_headers, course.id)
    assert duplicate.status_code == 409

    active = start_session(client, professor_headers, session["id"])
    assert active["status"] == "ACTIVE"

    present = mark(client, professor_headers, session["id"], student.id, "PRESENT")
    assert present.status_code == 201, present.text
    record = present.json()
    assert record["status"] == "PRESENT"
    assert record["student_number"] == "STU-001"

    duplicate_record = mark(
        client, professor_headers, session["id"], student.id, "ABSENT"
    )
    assert duplicate_record.status_code == 409

    absent = mark(
        client, professor_headers, session["id"], other_student.id, "ABSENT", "No show"
    )
    assert absent.status_code == 201

    updated = client.patch(
        f"{API}/attendance/records/{record['id']}",
        headers=professor_headers,
        json={"status": "LATE", "note": "Arrived late"},
    )
    assert updated.status_code == 200
    assert updated.json()["status"] == "LATE"

    detail = client.get(
        f"{API}/attendance/sessions/{session['id']}", headers=professor_headers
    )
    assert detail.status_code == 200
    assert len(detail.json()["records"]) == 2

    records = client.get(f"{API}/attendance/records", headers=professor_headers)
    assert records.status_code == 200
    assert records.json()["total"] == 2

    close = client.post(
        f"{API}/attendance/sessions/{session['id']}/close", headers=professor_headers
    )
    assert close.status_code == 200
    assert close.json()["status"] == "CLOSED"

    late_after_close = mark(
        client, professor_headers, session["id"], student.id, "PRESENT"
    )
    assert late_after_close.status_code == 400

    update_after_close = client.patch(
        f"{API}/attendance/records/{record['id']}",
        headers=professor_headers,
        json={"status": "PRESENT"},
    )
    assert update_after_close.status_code == 400

    restart = client.post(
        f"{API}/attendance/sessions/{session['id']}/start", headers=professor_headers
    )
    assert restart.status_code == 400

    stats = client.get(f"{API}/attendance/stats", headers=professor_headers)
    assert stats.status_code == 200
    data = stats.json()
    assert data["overall"]["total_records"] == 2
    assert data["overall"]["late"] == 1
    assert data["overall"]["absent"] == 1
    assert data["overall"]["attendance_rate"] == 50.0
    assert data["per_course"][0]["course_id"] == course.id


def test_marking_creates_student_notifications(
    client, professor_headers, student_headers, student, course, enrollment
):
    session = create_session(client, professor_headers, course.id).json()
    start_session(client, professor_headers, session["id"])
    response = mark(client, professor_headers, session["id"], student.id, "ABSENT")
    assert response.status_code == 201

    notifications = client.get(f"{API}/notifications", headers=student_headers)
    assert notifications.status_code == 200
    items = notifications.json()["items"]
    assert len(items) == 1
    assert items[0]["type"] == "ATTENDANCE_ABSENT"
    assert items[0]["is_read"] is False


def test_non_enrolled_student_cannot_be_marked(
    client, professor_headers, student, other_student, course, enrollment
):
    session = create_session(client, professor_headers, course.id).json()
    start_session(client, professor_headers, session["id"])
    response = mark(client, professor_headers, session["id"], other_student.id, "PRESENT")
    assert response.status_code == 400


def test_professor_cannot_manage_unassigned_sessions(
    client, professor_headers, professor, other_course, other_professor, auth, course
):
    forbidden = create_session(client, professor_headers, other_course.id)
    assert forbidden.status_code == 403

    session = create_session(client, professor_headers, course.id).json()
    start_session(client, professor_headers, session["id"])
    other_headers = auth("professor2@example.com")

    get_other = client.get(
        f"{API}/attendance/sessions/{session['id']}", headers=other_headers
    )
    assert get_other.status_code == 403

    list_other = client.get(
        f"{API}/attendance/records",
        headers=other_headers,
        params={"course_id": course.id},
    )
    assert list_other.status_code == 403


def test_student_attendance_history_and_statistics(
    client,
    professor_headers,
    student_headers,
    other_student_headers,
    student,
    other_student,
    course,
    enrollment,
    other_enrollment,
):
    first = create_session(
        client, professor_headers, course.id, session_date="2026-05-02"
    ).json()
    start_session(client, professor_headers, first["id"])
    mark(client, professor_headers, first["id"], student.id, "PRESENT")
    mark(client, professor_headers, first["id"], other_student.id, "ABSENT")
    client.post(
        f"{API}/attendance/sessions/{first['id']}/close", headers=professor_headers
    )

    second = create_session(
        client, professor_headers, course.id, session_date="2026-05-03", start_time="11:00:00"
    ).json()
    start_session(client, professor_headers, second["id"])
    mark(client, professor_headers, second["id"], student.id, "ABSENT")
    client.post(
        f"{API}/attendance/sessions/{second['id']}/close", headers=professor_headers
    )

    history = client.get(f"{API}/attendance/me", headers=student_headers)
    assert history.status_code == 200
    assert history.json()["total"] == 2

    filtered = client.get(
        f"{API}/attendance/me",
        headers=student_headers,
        params={"course_id": course.id, "status": "ABSENT"},
    )
    assert filtered.status_code == 200
    assert filtered.json()["total"] == 1

    presences = client.get(f"{API}/attendance/me/presences", headers=student_headers)
    assert presences.status_code == 200
    assert presences.json()["total"] == 1

    absences = client.get(f"{API}/attendance/me/absences", headers=student_headers)
    assert absences.status_code == 200
    assert absences.json()["total"] == 1

    lates = client.get(f"{API}/attendance/me/lates", headers=student_headers)
    assert lates.status_code == 200
    assert lates.json()["total"] == 0

    stats = client.get(f"{API}/attendance/me/stats", headers=student_headers)
    assert stats.status_code == 200
    data = stats.json()
    assert data["overall"]["total_records"] == 2
    assert data["overall"]["present"] == 1
    assert data["overall"]["absent"] == 1
    assert data["overall"]["attendance_rate"] == 50.0
    assert data["overall"]["absence_rate"] == 50.0
    assert data["per_course"][0]["course_id"] == course.id

    other_history = client.get(
        f"{API}/attendance/me", headers=other_student_headers
    )
    assert other_history.status_code == 200
    assert other_history.json()["total"] == 1


def test_student_cannot_modify_attendance(
    client, professor_headers, student_headers, student, course, enrollment
):
    session = create_session(client, professor_headers, course.id).json()
    start_session(client, professor_headers, session["id"])
    record = mark(
        client, professor_headers, session["id"], student.id, "PRESENT"
    ).json()

    create_attempt = client.post(
        f"{API}/attendance/sessions",
        headers=student_headers,
        json={
            "course_id": course.id,
            "session_date": "2026-06-01",
            "start_time": "09:00:00",
        },
    )
    assert create_attempt.status_code == 403

    update_attempt = client.patch(
        f"{API}/attendance/records/{record['id']}",
        headers=student_headers,
        json={"status": "ABSENT"},
    )
    assert update_attempt.status_code == 403

    mark_attempt = mark(
        client, student_headers, session["id"], student.id, "ABSENT"
    )
    assert mark_attempt.status_code == 403


def test_session_validation_and_filters(client, professor_headers, course):
    invalid_time = create_session(
        client,
        professor_headers,
        course.id,
        start_time="11:00:00",
        end_time="10:00:00",
    )
    assert invalid_time.status_code == 422

    invalid_date = create_session(
        client, professor_headers, course.id, session_date="not-a-date"
    )
    assert invalid_date.status_code == 422

    missing_course = create_session(client, professor_headers, 99999)
    assert missing_course.status_code == 404

    session = create_session(client, professor_headers, course.id).json()
    start_session(client, professor_headers, session["id"])

    listed = client.get(
        f"{API}/attendance/sessions",
        headers=professor_headers,
        params={"status": "ACTIVE", "course_id": course.id},
    )
    assert listed.status_code == 200
    assert listed.json()["total"] == 1
