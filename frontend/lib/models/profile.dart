import 'user.dart';

class AcademicGroup {
  final int id;
  final String name;
  final String? description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const AcademicGroup({
    required this.id,
    required this.name,
    this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory AcademicGroup.fromJson(Map<String, dynamic> json) {
    return AcademicGroup(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}

class StudentProfile {
  final int id;
  final String studentNumber;
  final AcademicGroup? academicGroup;
  final UserModel? user;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const StudentProfile({
    required this.id,
    required this.studentNumber,
    this.academicGroup,
    this.user,
    this.createdAt,
    this.updatedAt,
  });

  factory StudentProfile.fromJson(Map<String, dynamic> json) {
    final group = json['academic_group'];
    final user = json['user'];
    return StudentProfile(
      id: (json['id'] as num).toInt(),
      studentNumber: json['student_number'] as String? ?? '',
      academicGroup: group is Map<String, dynamic>
          ? AcademicGroup.fromJson(group)
          : null,
      user: user is Map<String, dynamic> ? UserModel.fromJson(user) : null,
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}

class ProfessorProfile {
  final int id;
  final String employeeNumber;
  final String? department;
  final UserModel? user;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const ProfessorProfile({
    required this.id,
    required this.employeeNumber,
    this.department,
    this.user,
    this.createdAt,
    this.updatedAt,
  });

  factory ProfessorProfile.fromJson(Map<String, dynamic> json) {
    final user = json['user'];
    return ProfessorProfile(
      id: (json['id'] as num).toInt(),
      employeeNumber: json['employee_number'] as String? ?? '',
      department: json['department'] as String?,
      user: user is Map<String, dynamic> ? UserModel.fromJson(user) : null,
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}

class AdminUser {
  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final String fullName;
  final String? photoPath;
  final Role role;
  final bool isActive;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final StudentProfile? student;
  final ProfessorProfile? professor;

  const AdminUser({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.role,
    required this.isActive,
    this.photoPath,
    this.lastLoginAt,
    this.createdAt,
    this.updatedAt,
    this.student,
    this.professor,
  });

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    final student = json['student'];
    final professor = json['professor'];
    return AdminUser(
      id: (json['id'] as num).toInt(),
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      fullName: json['full_name'] as String? ?? '',
      photoPath: json['photo_path'] as String?,
      role: Role.fromJson(json['role'] as String?),
      isActive: json['is_active'] as bool? ?? true,
      lastLoginAt: _parseDate(json['last_login_at']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
      student: student is Map<String, dynamic>
          ? StudentProfile.fromJson(student)
          : null,
      professor: professor is Map<String, dynamic>
          ? ProfessorProfile.fromJson(professor)
          : null,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}

class Enrollment {
  final int id;
  final int studentId;
  final int courseId;
  final DateTime? enrolledAt;

  const Enrollment({
    required this.id,
    required this.studentId,
    required this.courseId,
    this.enrolledAt,
  });

  factory Enrollment.fromJson(Map<String, dynamic> json) {
    final enrolled = json['enrolled_at'];
    return Enrollment(
      id: (json['id'] as num).toInt(),
      studentId: (json['student_id'] as num).toInt(),
      courseId: (json['course_id'] as num).toInt(),
      enrolledAt: enrolled == null ? null : DateTime.tryParse(enrolled.toString()),
    );
  }
}
