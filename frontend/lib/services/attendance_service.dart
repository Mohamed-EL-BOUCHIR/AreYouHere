import 'dart:typed_data';

import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/attendance.dart';
import '../models/page_result.dart';

class AttendanceService {
  final ApiClient apiClient;

  AttendanceService(this.apiClient);

  Future<PageResult<AttendanceSession>> listSessions({
    int? courseId,
    SessionStatus? status,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.attendanceSessions,
      queryParameters: {
        'course_id': courseId,
        'status': status?.apiValue,
        'date_from': dateFrom,
        'date_to': dateTo,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, AttendanceSession.fromJson);
  }

  Future<AttendanceSession> createSession({
    required int courseId,
    required String sessionDate,
    required String startTime,
    String? endTime,
  }) async {
    final payload = <String, dynamic>{
      'course_id': courseId,
      'session_date': sessionDate,
      'start_time': startTime,
    };
    if (endTime != null && endTime.isNotEmpty) payload['end_time'] = endTime;
    final data = await apiClient.post(
      ApiEndpoints.attendanceSessions,
      data: payload,
    ) as Map<String, dynamic>;
    return AttendanceSession.fromJson(data);
  }

  Future<AttendanceSession> getSession(int sessionId) async {
    final data = await apiClient.get(ApiEndpoints.attendanceSession(sessionId))
        as Map<String, dynamic>;
    return AttendanceSession.fromJson(data);
  }

  Future<Uint8List> downloadSessionVideo(int sessionId) =>
      apiClient.getBytes(ApiEndpoints.sessionVideo(sessionId));

  Future<AttendanceSession> startSession(int sessionId) async {
    final data = await apiClient.post(ApiEndpoints.startSession(sessionId))
        as Map<String, dynamic>;
    return AttendanceSession.fromJson(data);
  }

  Future<AttendanceSession> closeSession(int sessionId) async {
    final data = await apiClient.post(ApiEndpoints.closeSession(sessionId))
        as Map<String, dynamic>;
    return AttendanceSession.fromJson(data);
  }

  Future<AttendanceSession> cancelSession(int sessionId) async {
    final data = await apiClient.post(ApiEndpoints.cancelSession(sessionId))
        as Map<String, dynamic>;
    return AttendanceSession.fromJson(data);
  }

  Future<void> deleteSession(int sessionId) async {
    await apiClient.delete(ApiEndpoints.attendanceSession(sessionId));
  }

  Future<AttendanceRecord> markAttendance({
    required int sessionId,
    required int studentId,
    required AttendanceStatus status,
    String? note,
  }) async {
    final payload = <String, dynamic>{
      'student_id': studentId,
      'status': status.apiValue,
    };
    if (note != null && note.trim().isNotEmpty) payload['note'] = note.trim();
    final data = await apiClient.post(
      ApiEndpoints.sessionRecords(sessionId),
      data: payload,
    ) as Map<String, dynamic>;
    return AttendanceRecord.fromJson(data);
  }

  Future<AttendanceRecord> updateRecord(
    int recordId, {
    AttendanceStatus? status,
    String? note,
  }) async {
    final payload = <String, dynamic>{};
    if (status != null) payload['status'] = status.apiValue;
    if (note != null) payload['note'] = note.trim().isEmpty ? null : note.trim();
    final data = await apiClient.patch(
      ApiEndpoints.attendanceRecord(recordId),
      data: payload,
    ) as Map<String, dynamic>;
    return AttendanceRecord.fromJson(data);
  }

  Future<PageResult<AttendanceRecord>> listRecords({
    int? courseId,
    int? studentId,
    int? sessionId,
    AttendanceStatus? status,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.attendanceRecords,
      queryParameters: {
        'course_id': courseId,
        'student_id': studentId,
        'session_id': sessionId,
        'status': status?.apiValue,
        'date_from': dateFrom,
        'date_to': dateTo,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, AttendanceRecord.fromJson);
  }

  Future<AttendanceReport> stats({
    int? courseId,
    String? dateFrom,
    String? dateTo,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.attendanceStats,
      queryParameters: {
        'course_id': courseId,
        'date_from': dateFrom,
        'date_to': dateTo,
      },
    ) as Map<String, dynamic>;
    return AttendanceReport.fromJson(data);
  }

  Future<PageResult<AttendanceRecord>> myAttendance({
    int? courseId,
    AttendanceStatus? status,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.myAttendance,
      queryParameters: {
        'course_id': courseId,
        'status': status?.apiValue,
        'date_from': dateFrom,
        'date_to': dateTo,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, AttendanceRecord.fromJson);
  }

  Future<PageResult<AttendanceRecord>> myPresences({
    int? courseId,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.myPresences,
      queryParameters: {
        'course_id': courseId,
        'date_from': dateFrom,
        'date_to': dateTo,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, AttendanceRecord.fromJson);
  }

  Future<PageResult<AttendanceRecord>> myAbsences({
    int? courseId,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.myAbsences,
      queryParameters: {
        'course_id': courseId,
        'date_from': dateFrom,
        'date_to': dateTo,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, AttendanceRecord.fromJson);
  }

  Future<PageResult<AttendanceRecord>> myLates({
    int? courseId,
    String? dateFrom,
    String? dateTo,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.myLates,
      queryParameters: {
        'course_id': courseId,
        'date_from': dateFrom,
        'date_to': dateTo,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, AttendanceRecord.fromJson);
  }

  Future<AttendanceReport> myStats() async {
    final data = await apiClient.get(ApiEndpoints.myAttendanceStats)
        as Map<String, dynamic>;
    return AttendanceReport.fromJson(data);
  }
}
