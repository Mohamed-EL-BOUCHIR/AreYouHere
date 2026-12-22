class DashboardStats {
  final int totalStudents;
  final int totalProfessors;
  final int totalCourses;
  final int totalSessions;
  final int totalAttendanceRecords;
  final int totalAbsences;
  final int present;
  final int absent;
  final int late;
  final double attendanceRate;
  final double absenceRate;

  const DashboardStats({
    required this.totalStudents,
    required this.totalProfessors,
    required this.totalCourses,
    required this.totalSessions,
    required this.totalAttendanceRecords,
    required this.totalAbsences,
    required this.present,
    required this.absent,
    required this.late,
    required this.attendanceRate,
    required this.absenceRate,
  });

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    return DashboardStats(
      totalStudents: (json['total_students'] as num? ?? 0).toInt(),
      totalProfessors: (json['total_professors'] as num? ?? 0).toInt(),
      totalCourses: (json['total_courses'] as num? ?? 0).toInt(),
      totalSessions: (json['total_sessions'] as num? ?? 0).toInt(),
      totalAttendanceRecords: (json['total_attendance_records'] as num? ?? 0).toInt(),
      totalAbsences: (json['total_absences'] as num? ?? 0).toInt(),
      present: (json['present'] as num? ?? 0).toInt(),
      absent: (json['absent'] as num? ?? 0).toInt(),
      late: (json['late'] as num? ?? 0).toInt(),
      attendanceRate: (json['attendance_rate'] as num? ?? 0).toDouble(),
      absenceRate: (json['absence_rate'] as num? ?? 0).toDouble(),
    );
  }
}
