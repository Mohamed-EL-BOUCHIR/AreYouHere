import 'package:cross_file/cross_file.dart';
import 'package:dio/dio.dart';

import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/ai_video.dart';

class AiService {
  final ApiClient apiClient;

  AiService(this.apiClient);

  Future<VideoAnalysisResponse> analyzeVideo({
    required XFile video,
    required int sessionId,
    ProgressCallback? onSendProgress,
  }) async {
    final data = await apiClient.multipart(
      'POST',
      ApiEndpoints.analyzeVideo,
      fields: {'session_id': sessionId},
      file: video,
      fileField: 'file',
      fileName: video.name,
      receiveTimeout: const Duration(minutes: 10),
      onSendProgress: onSendProgress,
    ) as Map<String, dynamic>;
    return VideoAnalysisResponse.fromJson(data);
  }
}
