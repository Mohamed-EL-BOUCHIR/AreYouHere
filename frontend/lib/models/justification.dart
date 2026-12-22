import 'attendance.dart';

enum JustificationStatus {
  pending,
  approved,
  rejected;

  static JustificationStatus fromJson(String? value) {
    switch ((value ?? '').toUpperCase()) {
      case 'APPROVED':
        return JustificationStatus.approved;
      case 'REJECTED':
        return JustificationStatus.rejected;
      case 'PENDING':
      default:
        return JustificationStatus.pending;
    }
  }

  String get apiValue {
    switch (this) {
      case JustificationStatus.pending:
        return 'PENDING';
      case JustificationStatus.approved:
        return 'APPROVED';
      case JustificationStatus.rejected:
        return 'REJECTED';
    }
  }
}

class Justification {
  final int id;
  final int attendanceRecordId;
  final int studentId;
  final String studentNumber;
  final String studentName;
  final String description;
  final JustificationStatus status;
  final String? response;
  final String? documentFilename;
  final bool documentAvailable;
  final int? reviewedById;
  final String? reviewerName;
  final DateTime? reviewedAt;
  final DateTime? submittedAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final AttendanceRecord attendanceRecord;

  const Justification({
    required this.id,
    required this.attendanceRecordId,
    required this.studentId,
    required this.studentNumber,
    required this.studentName,
    required this.description,
    required this.status,
    this.response,
    this.documentFilename,
    required this.documentAvailable,
    this.reviewedById,
    this.reviewerName,
    this.reviewedAt,
    this.submittedAt,
    this.createdAt,
    this.updatedAt,
    required this.attendanceRecord,
  });

  factory Justification.fromJson(Map<String, dynamic> json) {
    return Justification(
      id: (json['id'] as num).toInt(),
      attendanceRecordId: (json['attendance_record_id'] as num).toInt(),
      studentId: (json['student_id'] as num).toInt(),
      studentNumber: json['student_number'] as String? ?? '',
      studentName: json['student_name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      status: JustificationStatus.fromJson(json['status'] as String?),
      response: json['response'] as String?,
      documentFilename: json['document_filename'] as String?,
      documentAvailable: json['document_available'] as bool? ?? false,
      reviewedById: (json['reviewed_by_id'] as num?)?.toInt(),
      reviewerName: json['reviewer_name'] as String?,
      reviewedAt: _parseDate(json['reviewed_at']),
      submittedAt: _parseDate(json['submitted_at']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
      attendanceRecord: AttendanceRecord.fromJson(
        json['attendance_record'] as Map<String, dynamic>,
      ),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}
