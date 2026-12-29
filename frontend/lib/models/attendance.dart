enum AttendanceStatus {
  present,
  absent,
  late;

  static AttendanceStatus fromJson(String? value) {
    switch ((value ?? '').toUpperCase()) {
      case 'PRESENT':
        return AttendanceStatus.present;
      case 'ABSENT':
        return AttendanceStatus.absent;
      case 'LATE':
      default:
        return AttendanceStatus.late;
    }
  }

  String get apiValue {
    switch (this) {
      case AttendanceStatus.present:
        return 'PRESENT';
      case AttendanceStatus.absent:
        return 'ABSENT';
      case AttendanceStatus.late:
        return 'LATE';
    }
  }
}

enum SessionStatus {
  scheduled,
  active,
  closed,
  cancelled;

  static SessionStatus fromJson(String? value) {
    switch ((value ?? '').toUpperCase()) {
      case 'SCHEDULED':
        return SessionStatus.scheduled;
      case 'ACTIVE':
        return SessionStatus.active;
      case 'CLOSED':
        return SessionStatus.closed;
      case 'CANCELLED':
      default:
        return SessionStatus.cancelled;
    }
  }

  String get apiValue {
    switch (this) {
      case SessionStatus.scheduled:
        return 'SCHEDULED';
      case SessionStatus.active:
        return 'ACTIVE';
      case SessionStatus.closed:
        return 'CLOSED';
      case SessionStatus.cancelled:
        return 'CANCELLED';
    }
  }
}

class AttendanceRecord {
  final int id;
  final int sessionId;
  final int studentId;
  final String studentNumber;
  final String studentName;
  final AttendanceStatus status;
  final String? note;
  final int? markedById;
  final DateTime? markedAt;
  final int? updatedById;
  final DateTime? updatedAt;
  final DateTime? sessionDate;
  final int courseId;
  final String courseCode;
  final String courseName;
  final bool sessionHasVideo;

  const AttendanceRecord({
    required this.id,
    required this.sessionId,
    required this.studentId,
    required this.studentNumber,
    required this.studentName,
    required this.status,
    this.note,
    this.markedById,
    this.markedAt,
    this.updatedById,
    this.updatedAt,
    this.sessionDate,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    this.sessionHasVideo = false,
  });

  factory AttendanceRecord.fromJson(Map<String, dynamic> json) {
    return AttendanceRecord(
      id: (json['id'] as num).toInt(),
      sessionId: (json['session_id'] as num).toInt(),
      studentId: (json['student_id'] as num).toInt(),
      studentNumber: json['student_number'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      status: AttendanceStatus.fromJson(json['status'] as String?),
      note: json['note'] as String?,
      markedById: (json['marked_by_id'] as num?)?.toInt(),
      markedAt: _parseDate(json['marked_at']),
      updatedById: (json['updated_by_id'] as num?)?.toInt(),
      updatedAt: _parseDate(json['updated_at']),
      sessionDate: _parseDate(json['session_date']),
      courseId: (json['course_id'] as num? ?? 0).toInt(),
      courseCode: json['course_code'] as String? ?? '',
      courseName: json['course_name'] as String? ?? '',
      sessionHasVideo: json['session_has_video'] as bool? ?? false,
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}

class AttendanceSession {
  final int id;
  final int courseId;
  final String courseCode;
  final String courseName;
  final int? professorId;
  final DateTime? sessionDate;
  final String startTime;
  final String? endTime;
  final SessionStatus status;
  final DateTime? closedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool hasVideo;
  final List<AttendanceRecord> records;

  const AttendanceSession({
    required this.id,
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    this.professorId,
    this.sessionDate,
    required this.startTime,
    this.endTime,
    required this.status,
    this.closedAt,
    this.createdAt,
    this.updatedAt,
    this.hasVideo = false,
    this.records = const [],
  });

  factory AttendanceSession.fromJson(Map<String, dynamic> json) {
    final rawRecords = json['records'];
    return AttendanceSession(
      id: (json['id'] as num).toInt(),
      courseId: (json['course_id'] as num).toInt(),
      courseCode: json['course_code'] as String? ?? '',
      courseName: json['course_name'] as String? ?? '',
      professorId: (json['professor_id'] as num?)?.toInt(),
      sessionDate: _parseDate(json['session_date']),
      startTime: json['start_time'] as String? ?? '',
      endTime: json['end_time'] as String?,
      status: SessionStatus.fromJson(json['status'] as String?),
      closedAt: _parseDate(json['closed_at']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
      hasVideo: json['has_video'] as bool? ?? false,
      records: rawRecords is List
          ? rawRecords
              .map((item) => AttendanceRecord.fromJson(item as Map<String, dynamic>))
              .toList()
          : const [],
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}

class AttendanceStats {
  final int totalRecords;
  final int present;
  final int absent;
  final int late;
  final double attendanceRate;
  final double absenceRate;

  const AttendanceStats({
    required this.totalRecords,
    required this.present,
    required this.absent,
    required this.late,
    required this.attendanceRate,
    required this.absenceRate,
  });

  factory AttendanceStats.fromJson(Map<String, dynamic> json) {
    return AttendanceStats(
      totalRecords: (json['total_records'] as num? ?? 0).toInt(),
      present: (json['present'] as num? ?? 0).toInt(),
      absent: (json['absent'] as num? ?? 0).toInt(),
      late: (json['late'] as num? ?? 0).toInt(),
      attendanceRate: (json['attendance_rate'] as num? ?? 0).toDouble(),
      absenceRate: (json['absence_rate'] as num? ?? 0).toDouble(),
    );
  }
}

class CourseAttendanceStats {
  final int courseId;
  final String courseCode;
  final String courseName;
  final AttendanceStats stats;

  const CourseAttendanceStats({
    required this.courseId,
    required this.courseCode,
    required this.courseName,
    required this.stats,
  });

  factory CourseAttendanceStats.fromJson(Map<String, dynamic> json) {
    return CourseAttendanceStats(
      courseId: (json['course_id'] as num).toInt(),
      courseCode: json['course_code'] as String? ?? '',
      courseName: json['course_name'] as String? ?? '',
      stats: AttendanceStats.fromJson(json),
    );
  }
}

class AttendanceReport {
  final AttendanceStats overall;
  final List<CourseAttendanceStats> perCourse;

  const AttendanceReport({required this.overall, required this.perCourse});

  factory AttendanceReport.fromJson(Map<String, dynamic> json) {
    final raw = json['per_course'];
    return AttendanceReport(
      overall: AttendanceStats.fromJson(json['overall'] as Map<String, dynamic>),
      perCourse: raw is List
          ? raw
              .map((item) => CourseAttendanceStats.fromJson(item as Map<String, dynamic>))
              .toList()
          : const [],
    );
  }
}
