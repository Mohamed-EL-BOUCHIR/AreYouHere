from tests.conftest import API


def detection_payload(session_id: int, *, course_id: int | None = None) -> dict:
    payload = {
        "detection_id": "det-123",
        "student_number": "STU-001",
        "session_id": session_id,
        "confidence": 0.98,
        "detected_at": "2026-01-01T10:00:00Z",
        "source": "classroom-camera",
    }
    if course_id is not None:
        payload["course_id"] = course_id
    return payload


def create_session(
    client,
    headers,
    course_id: int,
    *,
    session_date: str = "2026-05-01",
    start_time: str = "09:00:00",
):
    response = client.post(
        f"{API}/attendance/sessions",
        headers=headers,
        json={
            "course_id": course_id,
            "session_date": session_date,
            "start_time": start_time,
        },
    )
    assert response.status_code == 201, response.text
    return response.json()


def start_session(client, headers, session_id: int) -> None:
    response = client.post(
        f"{API}/attendance/sessions/{session_id}/start", headers=headers
    )
    assert response.status_code == 200, response.text


def close_session(client, headers, session_id: int) -> None:
    response = client.post(
        f"{API}/attendance/sessions/{session_id}/close", headers=headers
    )
    assert response.status_code == 200, response.text


def test_face_detection_requires_authentication(
    client, professor_headers, course
):
    session = create_session(client, professor_headers, course.id)
    start_session(client, professor_headers, session["id"])

    response = client.post(
        f"{API}/ai/face-detection",
        json=detection_payload(session["id"], course_id=course.id),
    )
    assert response.status_code == 401


def test_professor_with_active_session_reaches_disabled_ai(
    client, professor_headers, course
):
    session = create_session(client, professor_headers, course.id)
    start_session(client, professor_headers, session["id"])

    response = client.post(
        f"{API}/ai/face-detection",
        headers=professor_headers,
        json=detection_payload(session["id"], course_id=course.id),
    )
    assert response.status_code == 503
    assert response.json()["detail"] == "AI integration is disabled"


def test_admin_and_student_cannot_use_face_detection(
    client, professor_headers, admin_headers, student_headers, course
):
    session = create_session(client, professor_headers, course.id)
    start_session(client, professor_headers, session["id"])
    payload = detection_payload(session["id"], course_id=course.id)

    admin_response = client.post(
        f"{API}/ai/face-detection", headers=admin_headers, json=payload
    )
    assert admin_response.status_code == 403

    student_response = client.post(
        f"{API}/ai/face-detection", headers=student_headers, json=payload
    )
    assert student_response.status_code == 403


def test_professor_cannot_use_another_professors_session(
    client, professor_headers, auth, other_course
):
    other_headers = auth("professor2@example.com")
    session = create_session(client, other_headers, other_course.id)
    start_session(client, other_headers, session["id"])

    response = client.post(
        f"{API}/ai/face-detection",
        headers=professor_headers,
        json=detection_payload(session["id"], course_id=other_course.id),
    )
    assert response.status_code == 403


def test_face_detection_rejects_non_active_sessions(
    client, professor_headers, course
):
    scheduled = create_session(client, professor_headers, course.id)
    scheduled_response = client.post(
        f"{API}/ai/face-detection",
        headers=professor_headers,
        json=detection_payload(scheduled["id"], course_id=course.id),
    )
    assert scheduled_response.status_code == 400

    closed = create_session(
        client, professor_headers, course.id, start_time="10:00:00"
    )
    start_session(client, professor_headers, closed["id"])
    close_session(client, professor_headers, closed["id"])
    closed_response = client.post(
        f"{API}/ai/face-detection",
        headers=professor_headers,
        json=detection_payload(closed["id"], course_id=course.id),
    )
    assert closed_response.status_code == 400


def test_face_detection_rejects_unknown_session_and_course_mismatch(
    client, professor_headers, course, other_course
):
    unknown = client.post(
        f"{API}/ai/face-detection",
        headers=professor_headers,
        json=detection_payload(99999, course_id=course.id),
    )
    assert unknown.status_code == 404

    session = create_session(client, professor_headers, course.id)
    start_session(client, professor_headers, session["id"])
    mismatch = client.post(
        f"{API}/ai/face-detection",
        headers=professor_headers,
        json=detection_payload(session["id"], course_id=other_course.id),
    )
    assert mismatch.status_code == 400
