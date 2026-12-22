import 'dart:typed_data';

import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/profile.dart';

class ProfileService {
  final ApiClient apiClient;

  ProfileService(this.apiClient);

  Future<StudentProfile> getStudentProfile() async {
    final data = await apiClient.get(ApiEndpoints.studentProfile) as Map<String, dynamic>;
    return StudentProfile.fromJson(data);
  }

  Future<ProfessorProfile> getProfessorProfile() async {
    final data = await apiClient.get(ApiEndpoints.professorProfile) as Map<String, dynamic>;
    return ProfessorProfile.fromJson(data);
  }

  Future<Uint8List> getMyPhoto() => apiClient.getBytes(ApiEndpoints.myPhoto);
}
