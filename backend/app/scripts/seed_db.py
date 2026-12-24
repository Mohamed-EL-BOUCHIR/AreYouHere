import argparse
import shutil
import sys
from datetime import date, datetime, time, timedelta
from pathlib import Path

from sqlalchemy import func, select

from app.core.config import settings
from app.core.security import hash_password
from app.database.connection import SessionLocal
from app.models.absence_justification import AbsenceJustification
from app.models.academic_group import AcademicGroup
from app.models.attendance import AttendanceRecord, AttendanceSession
from app.models.course import Course
from app.models.enrollment import Enrollment
from app.models.enums import (
    AttendanceStatus,
    JustificationStatus,
    NotificationType,
    Role,
    SessionStatus,
)
from app.models.notification import Notification
from app.models.professor import Professor
from app.models.student import Student
from app.models.user import User

SEED_PASSWORD = "11111111"


def seed_database(reset: bool = False) -> None:
    db = SessionLocal()
    try:
        if reset:
            print("Resetting existing seed data...")

            # Clean tables in reverse dependency order
            db.query(AbsenceJustification).delete()
            db.query(AttendanceRecord).delete()
            db.query(AttendanceSession).delete()
            db.query(Enrollment).delete()
            db.query(Course).delete()
            db.query(Notification).delete()
            db.query(Student).delete()
            db.query(Professor).delete()
            db.query(AcademicGroup).delete()

            # Delete seeded users
            seeded_emails = [
                "admin@mail.com",
                "prof1@mail.com",
                "prof2@mail.com",
                "prof3@mail.com",
                "student1@mail.com",
                "student2@mail.com",
                "student3@mail.com",
                "student4@mail.com",
                "student5@mail.com",
            ]
            db.query(User).filter(User.email.in_(seeded_emails)).delete(
                synchronize_session=False
            )
            db.commit()

        hashed_pw = hash_password(SEED_PASSWORD)

        # 1. Create Admin
        admin_email = "admin@mail.com"
        admin_user = db.execute(
            select(User).where(func.lower(User.email) == admin_email)
        ).scalar_one_or_none()

        if not admin_user:
            admin_user = User(
                email=admin_email,
                hashed_password=hashed_pw,
                first_name="Admin",
                last_name="System",
                role=Role.ADMIN,
                is_active=True,
            )
            db.add(admin_user)
            db.commit()
            db.refresh(admin_user)
            print(f"✅ Created Admin: {admin_email} (password: {SEED_PASSWORD})")
        else:
            print(f"ℹ️ Admin already exists: {admin_email}")

        # 2. Create Academic Groups
        groups_data = [
            {"name": "L3 Informatique", "description": "Licence 3 Informatique"},
            {"name": "M1 Génie Logiciel", "description": "Master 1 Génie Logiciel"},
        ]
        groups = {}
        for g_data in groups_data:
            group = db.execute(
                select(AcademicGroup).where(AcademicGroup.name == g_data["name"])
            ).scalar_one_or_none()
            if not group:
                group = AcademicGroup(
                    name=g_data["name"], description=g_data["description"]
                )
                db.add(group)
                db.commit()
                db.refresh(group)
                print(f"✅ Created Academic Group: {group.name}")
            groups[group.name] = group

        # Prepare photo directory
        student_photos_dir = settings.upload_path / "users" / "students"
        student_photos_dir.mkdir(parents=True, exist_ok=True)
        sample_photo_source = (
            Path(__file__).resolve().parent.parent
            / "ai"
            / "assets"
            / "samples"
            / "oneperson.jpg"
        )

        # 3. Create Professors
        profs_data = [
            {
                "email": "prof1@mail.com",
                "first_name": "Alice",
                "last_name": "Martin",
                "emp_num": "EMP001",
                "dept": "Informatique",
            },
            {
                "email": "prof2@mail.com",
                "first_name": "Bernard",
                "last_name": "Dupont",
                "emp_num": "EMP002",
                "dept": "Mathématiques",
            },
            {
                "email": "prof3@mail.com",
                "first_name": "Claire",
                "last_name": "Lefebvre",
                "emp_num": "EMP003",
                "dept": "Génie Logiciel",
            },
        ]
        profs = {}
        for p_data in profs_data:
            user = db.execute(
                select(User).where(func.lower(User.email) == p_data["email"])
            ).scalar_one_or_none()

            if not user:
                user = User(
                    email=p_data["email"],
                    hashed_password=hashed_pw,
                    first_name=p_data["first_name"],
                    last_name=p_data["last_name"],
                    role=Role.PROFESSOR,
                    is_active=True,
                )
                db.add(user)
                db.commit()
                db.refresh(user)

                prof = Professor(
                    user_id=user.id,
                    employee_number=p_data["emp_num"],
                    department=p_data["dept"],
                )
                db.add(prof)
                db.commit()
                db.refresh(prof)
                print(f"✅ Created Professor: {p_data['email']} ({user.full_name})")
            else:
                prof = db.execute(
                    select(Professor).where(Professor.user_id == user.id)
                ).scalar_one()

            profs[p_data["email"]] = prof

        # 4. Create Students
        students_data = [
            {
                "email": "student1@mail.com",
                "first_name": "Thomas",
                "last_name": "Moreau",
                "stu_num": "STU001",
                "group": "L3 Informatique",
            },
            {
                "email": "student2@mail.com",
                "first_name": "Sophie",
                "last_name": "Bernard",
                "stu_num": "STU002",
                "group": "L3 Informatique",
            },
            {
                "email": "student3@mail.com",
                "first_name": "Lucas",
                "last_name": "Petit",
                "stu_num": "STU003",
                "group": "L3 Informatique",
            },
            {
                "email": "student4@mail.com",
                "first_name": "Emma",
                "last_name": "Roux",
                "stu_num": "STU004",
                "group": "M1 Génie Logiciel",
            },
            {
                "email": "student5@mail.com",
                "first_name": "Hugo",
                "last_name": "David",
                "stu_num": "STU005",
                "group": "M1 Génie Logiciel",
            },
        ]
        students = {}
        for s_idx, s_data in enumerate(students_data, start=1):
            user = db.execute(
                select(User).where(func.lower(User.email) == s_data["email"])
            ).scalar_one_or_none()

            # Copy sample profile photo if source exists
            photo_rel_path = None
            photo_dest = student_photos_dir / f"student_{s_idx}.jpg"
            if sample_photo_source.exists():
                shutil.copy(sample_photo_source, photo_dest)
                photo_rel_path = f"users/students/student_{s_idx}.jpg"

            if not user:
                user = User(
                    email=s_data["email"],
                    hashed_password=hashed_pw,
                    first_name=s_data["first_name"],
                    last_name=s_data["last_name"],
                    photo_path=photo_rel_path,
                    role=Role.STUDENT,
                    is_active=True,
                )
                db.add(user)
                db.commit()
                db.refresh(user)

                grp = groups.get(s_data["group"])
                student = Student(
                    user_id=user.id,
                    student_number=s_data["stu_num"],
                    academic_group_id=grp.id if grp else None,
                )
                db.add(student)
                db.commit()
                db.refresh(student)
                print(f"✅ Created Student: {s_data['email']} ({user.full_name})")
            else:
                student = db.execute(
                    select(Student).where(Student.user_id == user.id)
                ).scalar_one()

            students[s_data["email"]] = student

        # 5. Create Courses (1 Filière per Module)
        courses_data = [
            {
                "code": "CS101",
                "name": "Programmation Mobile (Flutter & Android)",
                "credits": 0,
                "prof": profs["prof1@mail.com"],
                "group": groups["L3 Informatique"],
            },
            {
                "code": "CS102",
                "name": "Bases de Données & REST API",
                "credits": 0,
                "prof": profs["prof2@mail.com"],
                "group": groups["L3 Informatique"],
            },
            {
                "code": "CS103",
                "name": "Intelligence Artificielle & Vision",
                "credits": 0,
                "prof": profs["prof3@mail.com"],
                "group": groups["M1 Génie Logiciel"],
            },
        ]
        courses = {}
        for c_data in courses_data:
            course = db.execute(
                select(Course).where(Course.code == c_data["code"])
            ).scalar_one_or_none()

            if not course:
                course = Course(
                    code=c_data["code"],
                    name=c_data["name"],
                    credits=c_data["credits"],
                    professor_id=c_data["prof"].id,
                    academic_group_id=c_data["group"].id,
                    is_active=True,
                )
                db.add(course)
                db.commit()
                db.refresh(course)
                print(f"✅ Created Course: {course.code} - {course.name}")

            courses[c_data["code"]] = course

        # 6. Enrollments (strictly matching each module's single Filière)
        for s_email in ["student1@mail.com", "student2@mail.com", "student3@mail.com"]:
            st = students[s_email]
            for c_code in ["CS101", "CS102"]:
                co = courses[c_code]
                existing_en = db.execute(
                    select(Enrollment).where(
                        Enrollment.student_id == st.id, Enrollment.course_id == co.id
                    )
                ).scalar_one_or_none()
                if not existing_en:
                    en = Enrollment(student_id=st.id, course_id=co.id)
                    db.add(en)
        for s_email in ["student4@mail.com", "student5@mail.com"]:
            st = students[s_email]
            for c_code in ["CS103"]:
                co = courses[c_code]
                existing_en = db.execute(
                    select(Enrollment).where(
                        Enrollment.student_id == st.id, Enrollment.course_id == co.id
                    )
                ).scalar_one_or_none()
                if not existing_en:
                    en = Enrollment(student_id=st.id, course_id=co.id)
                    db.add(en)
        db.commit()

        # 7. Create Attendance Sessions
        # Session 1: ACTIVE session for today (CS101, prof1)
        today = date.today()
        cs101 = courses["CS101"]
        prof1 = profs["prof1@mail.com"]

        active_session = db.execute(
            select(AttendanceSession).where(
                AttendanceSession.course_id == cs101.id,
                AttendanceSession.session_date == today,
                AttendanceSession.status == SessionStatus.ACTIVE,
            )
        ).scalar_one_or_none()

        if not active_session:
            active_session = AttendanceSession(
                course_id=cs101.id,
                professor_id=prof1.id,
                session_date=today,
                start_time=time(14, 0),
                end_time=time(16, 0),
                status=SessionStatus.ACTIVE,
            )
            db.add(active_session)
            db.commit()
            db.refresh(active_session)
            print(f"✅ Created ACTIVE Session for CS101 today ({today})")

        # Session 2: CLOSED session for yesterday (CS101, prof1)
        yesterday = today - timedelta(days=1)
        closed_session = db.execute(
            select(AttendanceSession).where(
                AttendanceSession.course_id == cs101.id,
                AttendanceSession.session_date == yesterday,
            )
        ).scalar_one_or_none()

        if not closed_session:
            closed_session = AttendanceSession(
                course_id=cs101.id,
                professor_id=prof1.id,
                session_date=yesterday,
                start_time=time(9, 0),
                end_time=time(11, 0),
                status=SessionStatus.CLOSED,
                closed_at=datetime.now(),
            )
            db.add(closed_session)
            db.commit()
            db.refresh(closed_session)

            # Records for yesterday (only PRESENT / ABSENT, no late logic)
            rec1 = AttendanceRecord(
                session_id=closed_session.id,
                student_id=students["student1@mail.com"].id,
                status=AttendanceStatus.PRESENT,
                marked_by_id=prof1.user_id,
            )
            rec2 = AttendanceRecord(
                session_id=closed_session.id,
                student_id=students["student2@mail.com"].id,
                status=AttendanceStatus.ABSENT,
                note="Absent lors de l'appel",
                marked_by_id=prof1.user_id,
            )
            rec3 = AttendanceRecord(
                session_id=closed_session.id,
                student_id=students["student3@mail.com"].id,
                status=AttendanceStatus.PRESENT,
                marked_by_id=prof1.user_id,
            )
            db.add_all([rec1, rec2, rec3])
            db.commit()
            db.refresh(rec2)
            print(f"✅ Created CLOSED Session for CS101 yesterday with 3 records")

            # 8. Create Justification for student2's absence
            justification = AbsenceJustification(
                attendance_record_id=rec2.id,
                student_id=students["student2@mail.com"].id,
                description="Rendez-vous médical urgent auprès du service de santé universitaire.",
                status=JustificationStatus.PENDING,
            )
            db.add(justification)
            db.commit()
            print("✅ Created Pending Absence Justification for student2@mail.com")

        # 9. Create Sample Notifications
        notif1 = Notification(
            user_id=students["student1@mail.com"].user_id,
            title="Présence enregistrée",
            message="Votre présence pour le cours CS101 a été validée.",
            type=NotificationType.ATTENDANCE_PRESENT,
            is_read=True,
        )
        notif2 = Notification(
            user_id=students["student2@mail.com"].user_id,
            title="Absence signalée",
            message="Une absence a été enregistrée pour le cours CS101. Vous pouvez soumettre une justification.",
            type=NotificationType.ATTENDANCE_ABSENT,
            is_read=False,
        )
        db.add_all([notif1, notif2])
        db.commit()

        print("\n" + "=" * 60)
        print(" 🎉 DATABASE SEEDED SUCCESSFULLY!")
        print("=" * 60)
        print(f" 🔑 ALL PASSWORDS: {SEED_PASSWORD}\n")
        print(" 👑 ADMIN:")
        print("    • admin@mail.com\n")
        print(" 👨‍🏫 PROFESSORS:")
        print("    • prof1@mail.com (CS101 - Programmation Mobile)")
        print("    • prof2@mail.com (CS102 - Bases de Données)")
        print("    • prof3@mail.com (CS103 - Intelligence Artificielle)\n")
        print(" 🎓 STUDENTS:")
        print("    • student1@mail.com (L3 Informatique)")
        print("    • student2@mail.com (L3 Informatique)")
        print("    • student3@mail.com (L3 Informatique)")
        print("    • student4@mail.com (M1 Génie Logiciel)")
        print("    • student5@mail.com (M1 Génie Logiciel)")
        print("=" * 60 + "\n")

    finally:
        db.close()


def main():
    parser = argparse.ArgumentParser(
        description="Seed the database with test accounts and sample data"
    )
    parser.add_argument(
        "--reset",
        action="store_true",
        help="Reset/delete previously seeded test data before seeding",
    )
    args = parser.parse_args()
    seed_database(reset=args.reset)


if __name__ == "__main__":
    main()
