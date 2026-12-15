import os
import tempfile
from pathlib import Path

TEST_ROOT = Path(tempfile.mkdtemp(prefix="attendance-tests-"))
os.environ["DATABASE_URL"] = f"sqlite:///{TEST_ROOT / 'test.db'}"
os.environ["SECRET_KEY"] = "test-secret-key-with-more-than-32-characters"
os.environ["ENVIRONMENT"] = "test"
os.environ["UPLOAD_DIR"] = str(TEST_ROOT / "uploads")
os.environ["MAX_UPLOAD_SIZE"] = "1048576"
os.environ["AI_INTEGRATION_ENABLED"] = "false"
os.environ["ADMIN_EMAIL"] = "admin@example.com"
os.environ["ADMIN_PASSWORD"] = "Password123!"

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import event
from sqlalchemy.orm import Session

import app.models
from app.core.security import hash_password
from app.database.base import Base
from app.database.connection import SessionLocal, engine
from app.main import app
from app.models.course import Course
from app.models.enrollment import Enrollment
from app.models.enums import Role
from app.models.professor import Professor
from app.models.student import Student
from app.models.user import User

DEFAULT_PASSWORD = "Password123!"
API = "/api/v1"

JPEG_PHOTO = b"\xff\xd8\xff\xe0" + b"0" * 128 + b"\xff\xd9"
PNG_PHOTO = b"\x89PNG\r\n\x1a\n" + b"0" * 128 + b"IEND\xaeB`\x82"


def create_account(
    client,
    headers: dict[str, str],
    *,
    role: str,
    email: str,
    first_name: str = "Test",
    last_name: str = "User",
    password: str = DEFAULT_PASSWORD,
    photo: bytes | None = JPEG_PHOTO,
    photo_name: str = "photo.jpg",
    photo_type: str = "image/jpeg",
    **profile,
):
    data = {
        "role": role,
        "email": email,
        "password": password,
        "first_name": first_name,
        "last_name": last_name,
    }
    data.update({key: str(value) for key, value in profile.items() if value is not None})
    files = (
        {"photo": (photo_name, photo, photo_type)} if photo is not None else None
    )
    return client.post(
        f"{API}/admin/users", headers=headers, data=data, files=files
    )


@event.listens_for(engine, "connect")
def _enable_sqlite_foreign_keys(dbapi_connection, connection_record):
    cursor = dbapi_connection.cursor()
    cursor.execute("PRAGMA foreign_keys=ON")
    cursor.close()


@pytest.fixture(autouse=True)
def reset_database():
    Base.metadata.drop_all(bind=engine)
    Base.metadata.create_all(bind=engine)
    yield


@pytest.fixture
def db() -> Session:
    session = SessionLocal()
    try:
        yield session
    finally:
        session.close()


@pytest.fixture
def client():
    with TestClient(app) as test_client:
        yield test_client


def create_user(
    db: Session,
    *,
    email: str,
    role: Role,
    full_name: str | None = None,
    password: str = DEFAULT_PASSWORD,
    is_active: bool = True,
) -> User:
    display_name = full_name or email.split("@")[0].replace(".", " ").title()
    first_name, _, last_name = display_name.partition(" ")
    user = User(
        email=email.lower(),
        hashed_password=hash_password(password),
        first_name=first_name,
        last_name=last_name or "User",
        role=role,
        is_active=is_active,
    )
    db.add(user)
    db.commit()
    db.refresh(user)
    return user


@pytest.fixture
def admin(db: Session) -> User:
    return create_user(db, email="admin@example.com", role=Role.ADMIN, full_name="Admin User")


@pytest.fixture
def professor(db: Session) -> Professor:
    user = create_user(
        db, email="professor@example.com", role=Role.PROFESSOR, full_name="Professor One"
    )
    profile = Professor(user_id=user.id, employee_number="EMP-001", department="Computer Science")
    db.add(profile)
    db.commit()
    db.refresh(profile)
    return profile


@pytest.fixture
def other_professor(db: Session) -> Professor:
    user = create_user(
        db, email="professor2@example.com", role=Role.PROFESSOR, full_name="Professor Two"
    )
    profile = Professor(user_id=user.id, employee_number="EMP-002", department="Mathematics")
    db.add(profile)
    db.commit()
    db.refresh(profile)
    return profile


@pytest.fixture
def student(db: Session) -> Student:
    user = create_user(
        db, email="student@example.com", role=Role.STUDENT, full_name="Student One"
    )
    profile = Student(user_id=user.id, student_number="STU-001")
    db.add(profile)
    db.commit()
    db.refresh(profile)
    return profile


@pytest.fixture
def other_student(db: Session) -> Student:
    user = create_user(
        db, email="student2@example.com", role=Role.STUDENT, full_name="Student Two"
    )
    profile = Student(user_id=user.id, student_number="STU-002")
    db.add(profile)
    db.commit()
    db.refresh(profile)
    return profile


@pytest.fixture
def inactive_user(db: Session) -> User:
    return create_user(
        db,
        email="inactive@example.com",
        role=Role.STUDENT,
        full_name="Inactive Student",
        is_active=False,
    )


@pytest.fixture
def course(db: Session, professor: Professor) -> Course:
    item = Course(
        code="CS101",
        name="Introduction to Computer Science",
        description="Foundations",
        credits=4,
        professor_id=professor.id,
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


@pytest.fixture
def other_course(db: Session, other_professor: Professor) -> Course:
    item = Course(
        code="MA101",
        name="Calculus",
        credits=3,
        professor_id=other_professor.id,
    )
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


@pytest.fixture
def enrollment(db: Session, course: Course, student: Student) -> Enrollment:
    item = Enrollment(student_id=student.id, course_id=course.id)
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


@pytest.fixture
def other_enrollment(db: Session, course: Course, other_student: Student) -> Enrollment:
    item = Enrollment(student_id=other_student.id, course_id=course.id)
    db.add(item)
    db.commit()
    db.refresh(item)
    return item


@pytest.fixture
def login(client):
    def _login(email: str, password: str = DEFAULT_PASSWORD) -> dict:
        response = client.post(
            f"{API}/auth/login", json={"email": email, "password": password}
        )
        assert response.status_code == 200, response.text
        return response.json()

    return _login


@pytest.fixture
def auth(login):
    def _auth(email: str, password: str = DEFAULT_PASSWORD) -> dict[str, str]:
        tokens = login(email, password)
        return {"Authorization": f"Bearer {tokens['access_token']}"}

    return _auth


@pytest.fixture
def admin_headers(auth, admin) -> dict[str, str]:
    return auth("admin@example.com")


@pytest.fixture
def professor_headers(auth, professor) -> dict[str, str]:
    return auth("professor@example.com")


@pytest.fixture
def student_headers(auth, student) -> dict[str, str]:
    return auth("student@example.com")


@pytest.fixture
def other_student_headers(auth, other_student) -> dict[str, str]:
    return auth("student2@example.com")
