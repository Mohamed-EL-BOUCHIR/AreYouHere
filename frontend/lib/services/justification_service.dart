import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';

import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/justification.dart';
import '../models/page_result.dart';

class JustificationService {
  final ApiClient apiClient;

  JustificationService(this.apiClient);

  Future<Justification> submit({
    required int attendanceRecordId,
    required String description,
    XFile? document,
  }) async {
    final data = await apiClient.multipart(
      'POST',
      ApiEndpoints.justifications,
      fields: {
        'attendance_record_id': attendanceRecordId,
        'description': description.trim(),
      },
      file: document,
    ) as Map<String, dynamic>;
    return Justification.fromJson(data);
  }

  Future<PageResult<Justification>> listMine({
    JustificationStatus? status,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.myJustifications,
      queryParameters: {
        'status': status?.apiValue,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, Justification.fromJson);
  }

  Future<PageResult<Justification>> listForReview({
    JustificationStatus? status,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.justifications,
      queryParameters: {
        'status': status?.apiValue,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, Justification.fromJson);
  }

  Future<Justification> get(int id) async {
    final data = await apiClient.get(ApiEndpoints.justification(id))
        as Map<String, dynamic>;
    return Justification.fromJson(data);
  }

  Future<Justification> review(
    int id, {
    required JustificationStatus status,
    String? response,
    bool? markPresent,
  }) async {
    final payload = <String, dynamic>{
      'status': status.apiValue,
      'mark_present': markPresent ?? (status == JustificationStatus.approved),
    };
    if (response != null && response.trim().isNotEmpty) {
      payload['response'] = response.trim();
    }
    final data = await apiClient.patch(
      ApiEndpoints.reviewJustification(id),
      data: payload,
    ) as Map<String, dynamic>;
    return Justification.fromJson(data);
  }

  Future<void> cancel(int id) async {
    await apiClient.delete(ApiEndpoints.justification(id));
  }

  Future<Uint8List> downloadDocument(int id) =>
      apiClient.getBytes(ApiEndpoints.justificationDocument(id));
}
