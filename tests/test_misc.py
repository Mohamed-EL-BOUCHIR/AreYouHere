from tests.conftest import API


def test_health_docs_and_security_headers(client):
    health = client.get("/health")
    assert health.status_code == 200
    assert health.headers["X-Content-Type-Options"] == "nosniff"
    assert health.headers["X-Frame-Options"] == "DENY"

    assert client.get("/docs").status_code == 200
    assert client.get("/redoc").status_code == 200

    schema = client.get("/openapi.json")
    assert schema.status_code == 200
    data = schema.json()
    assert data["info"]["title"]
    assert "/api/v1/auth/login" in data["paths"]
    assert "/api/v1/ai/face-detection" in data["paths"]


def test_cors_configuration(client):
    response = client.options(
        f"{API}/auth/login",
        headers={
            "Origin": "http://localhost:3000",
            "Access-Control-Request-Method": "POST",
        },
    )
    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == "http://localhost:3000"


def test_ai_endpoint_is_disabled(client, admin_headers):
    payload = {
        "detection_id": "det-123",
        "student_number": "STU-001",
        "session_id": 1,
        "confidence": 0.98,
        "detected_at": "2026-01-01T10:00:00Z",
        "source": "external-ai",
    }
    response = client.post(f"{API}/ai/face-detection", json=payload)
    assert response.status_code == 503
    assert response.json()["detail"] == "AI integration is disabled"

    with_key = client.post(
        f"{API}/ai/face-detection",
        json=payload,
        headers={"X-AI-API-Key": "any-key"},
    )
    assert with_key.status_code == 503


def test_professor_and_student_course_lists(
    client,
    admin_headers,
    professor_headers,
    student_headers,
    course,
    enrollment,
):
    professor_courses = client.get(f"{API}/courses/mine", headers=professor_headers)
    assert professor_courses.status_code == 200
    assert [item["id"] for item in professor_courses.json()] == [course.id]

    student_courses = client.get(f"{API}/courses/mine", headers=student_headers)
    assert student_courses.status_code == 200
    assert [item["id"] for item in student_courses.json()] == [course.id]

    admin_courses = client.get(f"{API}/courses/mine", headers=admin_headers)
    assert admin_courses.status_code == 200
    assert len(admin_courses.json()) == 1


def test_profile_endpoints(client, professor_headers, student_headers):
    professor_profile = client.get(f"{API}/professors/me", headers=professor_headers)
    assert professor_profile.status_code == 200
    assert professor_profile.json()["employee_number"] == "EMP-001"

    student_profile = client.get(f"{API}/students/me", headers=student_headers)
    assert student_profile.status_code == 200
    assert student_profile.json()["student_number"] == "STU-001"


def test_unknown_resources_and_routes(client, admin_headers):
    assert client.get("/does-not-exist").status_code == 404
    assert client.get(f"{API}/students/99999", headers=admin_headers).status_code == 404
    assert (
        client.get(f"{API}/admin/users/99999", headers=admin_headers).status_code == 404
    )
    assert (
        client.get(f"{API}/justifications/99999", headers=admin_headers).status_code
        == 404
    )


def test_invalid_query_parameters(client, admin_headers, professor_headers):
    assert (
        client.get(
            f"{API}/admin/users", headers=admin_headers, params={"page": -1}
        ).status_code
        == 422
    )
    assert (
        client.get(
            f"{API}/attendance/records",
            headers=professor_headers,
            params={"status": "UNKNOWN"},
        ).status_code
        == 422
    )
