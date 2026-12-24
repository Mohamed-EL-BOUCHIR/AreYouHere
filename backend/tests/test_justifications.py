from tests.conftest import API

PDF = b"%PDF-1.4 test justification document"


def create_absent_record(
    client,
    professor_headers,
    course_id,
    student_id,
    *,
    session_date="2026-07-01",
    start_time="09:00:00",
):
    session = client.post(
        f"{API}/attendance/sessions",
        headers=professor_headers,
        json={
            "course_id": course_id,
            "session_date": session_date,
            "start_time": start_time,
        },
    ).json()
    client.post(f"{API}/attendance/sessions/{session['id']}/start", headers=professor_headers)
    record = client.post(
        f"{API}/attendance/sessions/{session['id']}/records",
        headers=professor_headers,
        json={"student_id": student_id, "status": "ABSENT"},
    ).json()
    return session, record


def submit_claim(client, headers, record_id, *, description=None, with_file=True):
    files = {"file": ("proof.pdf", PDF, "application/pdf")} if with_file else None
    return client.post(
        f"{API}/justifications",
        headers=headers,
        data={
            "attendance_record_id": str(record_id),
            "description": description
            or "I was unable to attend due to a documented medical appointment.",
        },
        files=files,
    )


def test_student_submits_and_professor_approves_justification(
    client,
    professor,
    professor_headers,
    student_headers,
    student,
    course,
    enrollment,
):
    session, record = create_absent_record(
        client, professor_headers, course.id, student.id
    )
    response = submit_claim(client, student_headers, record["id"])
    assert response.status_code == 201, response.text
    justification = response.json()
    assert justification["status"] == "PENDING"
    assert justification["document_available"] is True
    assert justification["attendance_record"]["status"] == "ABSENT"

    professor_notifications = client.get(
        f"{API}/notifications", headers=professor_headers
    )
    assert professor_notifications.status_code == 200
    assert professor_notifications.json()["items"][0]["type"] == (
        "JUSTIFICATION_SUBMITTED"
    )

    download = client.get(
        f"{API}/justifications/{justification['id']}/document",
        headers=student_headers,
    )
    assert download.status_code == 200
    assert download.content.startswith(b"%PDF-")

    mine = client.get(f"{API}/justifications/me", headers=student_headers)
    assert mine.status_code == 200
    assert mine.json()["total"] == 1

    review = client.patch(
        f"{API}/justifications/{justification['id']}/review",
        headers=professor_headers,
        json={"status": "APPROVED", "response": "Medical certificate accepted"},
    )
    assert review.status_code == 200, review.text
    reviewed = review.json()
    assert reviewed["status"] == "APPROVED"
    assert reviewed["reviewed_by_id"] == professor.id
    assert reviewed["reviewer_name"] == "Professor One"
    assert reviewed["reviewed_at"] is not None
    assert reviewed["attendance_record"]["status"] == "ABSENT"

    student_notifications = client.get(
        f"{API}/notifications", headers=student_headers
    )
    types = [item["type"] for item in student_notifications.json()["items"]]
    assert "JUSTIFICATION_APPROVED" in types

    records = client.get(
        f"{API}/attendance/records",
        headers=professor_headers,
        params={"student_id": student.id, "course_id": course.id},
    )
    assert records.status_code == 200
    assert records.json()["items"][0]["status"] == "ABSENT"

    review_again = client.patch(
        f"{API}/justifications/{justification['id']}/review",
        headers=professor_headers,
        json={"status": "REJECTED", "response": "Too late"},
    )
    assert review_again.status_code == 409

    cancel_approved = client.delete(
        f"{API}/justifications/{justification['id']}", headers=student_headers
    )
    assert cancel_approved.status_code == 400


def test_rejection_requires_reason_and_notifies_student(
    client, professor_headers, student_headers, student, course, enrollment
):
    _, record = create_absent_record(
        client, professor_headers, course.id, student.id, session_date="2026-07-02"
    )
    justification = submit_claim(client, student_headers, record["id"]).json()

    missing_reason = client.patch(
        f"{API}/justifications/{justification['id']}/review",
        headers=professor_headers,
        json={"status": "REJECTED"},
    )
    assert missing_reason.status_code == 422

    rejected = client.patch(
        f"{API}/justifications/{justification['id']}/review",
        headers=professor_headers,
        json={"status": "REJECTED", "response": "Document is unreadable"},
    )
    assert rejected.status_code == 200
    assert rejected.json()["status"] == "REJECTED"

    notifications = client.get(f"{API}/notifications", headers=student_headers)
    types = [item["type"] for item in notifications.json()["items"]]
    assert "JUSTIFICATION_REJECTED" in types


def test_justification_access_is_scoped(
    client,
    professor_headers,
    student_headers,
    other_student_headers,
    student,
    other_student,
    course,
    enrollment,
    auth,
    admin_headers,
    other_professor,
):
    _, record = create_absent_record(
        client, professor_headers, course.id, student.id, session_date="2026-07-03"
    )
    justification = submit_claim(client, student_headers, record["id"]).json()

    other_view = client.get(
        f"{API}/justifications/{justification['id']}", headers=other_student_headers
    )
    assert other_view.status_code == 403

    other_download = client.get(
        f"{API}/justifications/{justification['id']}/document",
        headers=other_student_headers,
    )
    assert other_download.status_code == 403

    other_professor_headers = auth("professor2@example.com")
    other_review = client.patch(
        f"{API}/justifications/{justification['id']}/review",
        headers=other_professor_headers,
        json={"status": "APPROVED"},
    )
    assert other_review.status_code == 403

    other_list = client.get(f"{API}/justifications", headers=other_professor_headers)
    assert other_list.status_code == 200
    assert other_list.json()["total"] == 0

    admin_list = client.get(f"{API}/justifications", headers=admin_headers)
    assert admin_list.status_code == 200
    assert admin_list.json()["total"] >= 1

    admin_detail = client.get(
        f"{API}/justifications/{justification['id']}", headers=admin_headers
    )
    assert admin_detail.status_code == 200

    admin_review = client.patch(
        f"{API}/justifications/{justification['id']}/review",
        headers=admin_headers,
        json={"status": "APPROVED"},
    )
    assert admin_review.status_code == 403


def test_submit_validation_rules(
    client,
    professor_headers,
    student_headers,
    student,
    other_student,
    course,
    enrollment,
    other_enrollment,
    other_student_headers,
):
    session, record = create_absent_record(
        client, professor_headers, course.id, student.id, session_date="2026-07-04"
    )
    first = submit_claim(client, student_headers, record["id"])
    assert first.status_code == 201

    duplicate = submit_claim(client, student_headers, record["id"])
    assert duplicate.status_code == 409

    present_record = client.post(
        f"{API}/attendance/sessions/{session['id']}/records",
        headers=professor_headers,
        json={"student_id": other_student.id, "status": "PRESENT"},
    ).json()
    present_claim = submit_claim(client, other_student_headers, present_record["id"])
    assert present_claim.status_code == 400

    _, other_record = create_absent_record(
        client,
        professor_headers,
        course.id,
        other_student.id,
        session_date="2026-07-05",
    )
    wrong_owner = submit_claim(client, student_headers, other_record["id"])
    assert wrong_owner.status_code == 403

    too_short = client.post(
        f"{API}/justifications",
        headers=student_headers,
        data={"attendance_record_id": str(other_record["id"]), "description": "short"},
    )
    assert too_short.status_code == 422



def test_file_validation(
    client, professor_headers, student_headers, student, course, enrollment
):
    _, record = create_absent_record(
        client, professor_headers, course.id, student.id, session_date="2026-07-06"
    )
    unsupported = client.post(
        f"{API}/justifications",
        headers=student_headers,
        data={
            "attendance_record_id": str(record["id"]),
            "description": "This is a sufficiently long justification description.",
        },
        files={"file": ("malware.exe", b"MZ\x90\x00", "application/octet-stream")},
    )
    assert unsupported.status_code == 415

    oversized = client.post(
        f"{API}/justifications",
        headers=student_headers,
        data={
            "attendance_record_id": str(record["id"]),
            "description": "This is a sufficiently long justification description.",
        },
        files={"file": ("huge.pdf", b"%PDF-" + b"a" * (1024 * 1024 + 1), "application/pdf")},
    )
    assert oversized.status_code == 413

    empty = client.post(
        f"{API}/justifications",
        headers=student_headers,
        data={
            "attendance_record_id": str(record["id"]),
            "description": "This is a sufficiently long justification description.",
        },
        files={"file": ("empty.pdf", b"", "application/pdf")},
    )
    assert empty.status_code == 400


def test_student_cancels_pending_justification(
    client, professor_headers, student_headers, student, course, enrollment
):
    _, record = create_absent_record(
        client, professor_headers, course.id, student.id, session_date="2026-07-07"
    )
    justification = submit_claim(client, student_headers, record["id"]).json()

    cancelled = client.delete(
        f"{API}/justifications/{justification['id']}", headers=student_headers
    )
    assert cancelled.status_code == 200

    missing = client.get(
        f"{API}/justifications/{justification['id']}", headers=student_headers
    )
    assert missing.status_code == 404


def test_no_document_justification_and_missing_document(
    client, professor_headers, student_headers, student, course, enrollment
):
    _, record = create_absent_record(
        client, professor_headers, course.id, student.id, session_date="2026-07-08"
    )
    justification = submit_claim(
        client, student_headers, record["id"], with_file=False
    ).json()
    assert justification["document_available"] is False

    download = client.get(
        f"{API}/justifications/{justification['id']}/document",
        headers=student_headers,
    )
    assert download.status_code == 404


def test_approving_justification_marks_student_present_on_closed_session(
    client, professor_headers, student_headers, student, course, enrollment
):
    session, record = create_absent_record(
        client, professor_headers, course.id, student.id, session_date="2026-07-09"
    )
    closed = client.post(
        f"{API}/attendance/sessions/{session['id']}/close",
        headers=professor_headers,
    )
    assert closed.status_code == 200

    # Closed sessions cannot be edited directly.
    direct_edit = client.patch(
        f"{API}/attendance/records/{record['id']}",
        headers=professor_headers,
        json={"status": "PRESENT"},
    )
    assert direct_edit.status_code == 400

    # Student submits a reclamation, and professor approves it with mark_present=True.
    justification = submit_claim(client, student_headers, record["id"]).json()
    reviewed = client.patch(
        f"{API}/justifications/{justification['id']}/review",
        headers=professor_headers,
        json={
            "status": "APPROVED",
            "response": "Visible in session video",
            "mark_present": True,
        },
    )
    assert reviewed.status_code == 200
    assert reviewed.json()["attendance_record"]["status"] == "PRESENT"
