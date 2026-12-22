import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';

import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/dashboard_stats.dart';
import '../models/page_result.dart';
import '../models/profile.dart';
import '../models/user.dart';

class AdminService {
  final ApiClient apiClient;

  AdminService(this.apiClient);

  Future<DashboardStats> dashboard() async {
    final data = await apiClient.get(ApiEndpoints.adminDashboard)
        as Map<String, dynamic>;
    return DashboardStats.fromJson(data);
  }

  Future<PageResult<AdminUser>> listUsers({
    Role? role,
    String? search,
    bool? isActive,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.adminUsers,
      queryParameters: {
        'role': role?.apiValue,
        'search': search,
        'is_active': isActive,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, AdminUser.fromJson);
  }

  Future<AdminUser> getUser(int id) async {
    final data = await apiClient.get(ApiEndpoints.adminUser(id))
        as Map<String, dynamic>;
    return AdminUser.fromJson(data);
  }

  Future<Uint8List> getUserPhoto(int id) =>
      apiClient.getBytes(ApiEndpoints.adminUserPhoto(id));

  Future<AdminUser> createUser({
    required Role role,
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    bool isActive = true,
    String? studentNumber,
    int? academicGroupId,
    String? employeeNumber,
    String? department,
    XFile? photo,
  }) async {
    final fields = <String, dynamic>{
      'role': role == Role.student ? 'student' : 'professor',
      'email': email.trim(),
      'password': password,
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'is_active': isActive,
    };
    if (role == Role.student) {
      if (studentNumber != null) fields['student_number'] = studentNumber.trim();
      if (academicGroupId != null) fields['academic_group_id'] = academicGroupId;
    } else {
      if (employeeNumber != null) fields['employee_number'] = employeeNumber.trim();
      if (department != null && department.trim().isNotEmpty) {
        fields['department'] = department.trim();
      }
    }
    final data = await apiClient.multipart(
      'POST',
      ApiEndpoints.adminUsers,
      fields: fields,
      file: photo,
      fileField: 'photo',
      receiveTimeout: const Duration(minutes: 2),
    ) as Map<String, dynamic>;
    return AdminUser.fromJson(data);
  }

  Future<AdminUser> updateUser(
    int id, {
    String? email,
    String? password,
    String? firstName,
    String? lastName,
    bool? isActive,
    String? studentNumber,
    int? academicGroupId,
    bool clearAcademicGroup = false,
    String? employeeNumber,
    String? department,
    XFile? photo,
    bool removePhoto = false,
  }) async {
    final fields = <String, dynamic>{};
    if (email != null) fields['email'] = email.trim();
    if (password != null && password.isNotEmpty) fields['password'] = password;
    if (firstName != null) fields['first_name'] = firstName.trim();
    if (lastName != null) fields['last_name'] = lastName.trim();
    if (isActive != null) fields['is_active'] = isActive;
    if (studentNumber != null) fields['student_number'] = studentNumber.trim();
    if (clearAcademicGroup) {
      fields['clear_academic_group'] = true;
    } else if (academicGroupId != null) {
      fields['academic_group_id'] = academicGroupId;
    }
    if (employeeNumber != null) fields['employee_number'] = employeeNumber.trim();
    if (department != null) fields['department'] = department.trim();
    if (removePhoto) fields['remove_photo'] = true;
    final data = await apiClient.multipart(
      'PATCH',
      ApiEndpoints.adminUser(id),
      fields: fields,
      file: photo,
      fileField: 'photo',
      receiveTimeout: const Duration(minutes: 2),
    ) as Map<String, dynamic>;
    return AdminUser.fromJson(data);
  }

  Future<AdminUser> activateUser(int id) async {
    final data = await apiClient.post(ApiEndpoints.adminUserActivate(id))
        as Map<String, dynamic>;
    return AdminUser.fromJson(data);
  }

  Future<AdminUser> deactivateUser(int id) async {
    final data = await apiClient.post(ApiEndpoints.adminUserDeactivate(id))
        as Map<String, dynamic>;
    return AdminUser.fromJson(data);
  }

  Future<void> deleteUser(int id) async {
    await apiClient.delete(ApiEndpoints.adminUser(id));
  }

  Future<List<AcademicGroup>> listGroups() async {
    final data = await apiClient.get(ApiEndpoints.adminGroups) as List<dynamic>;
    return data
        .map((item) => AcademicGroup.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<AcademicGroup> getGroup(int id) async {
    final data = await apiClient.get(ApiEndpoints.adminGroup(id))
        as Map<String, dynamic>;
    return AcademicGroup.fromJson(data);
  }

  Future<AcademicGroup> createGroup({
    required String name,
    String? description,
  }) async {
    final payload = <String, dynamic>{'name': name.trim()};
    if (description != null && description.trim().isNotEmpty) {
      payload['description'] = description.trim();
    }
    final data = await apiClient.post(ApiEndpoints.adminGroups, data: payload)
        as Map<String, dynamic>;
    return AcademicGroup.fromJson(data);
  }

  Future<AcademicGroup> updateGroup(
    int id, {
    String? name,
    String? description,
  }) async {
    final payload = <String, dynamic>{};
    if (name != null) payload['name'] = name.trim();
    if (description != null) payload['description'] = description.trim();
    final data = await apiClient.patch(
      ApiEndpoints.adminGroup(id),
      data: payload,
    ) as Map<String, dynamic>;
    return AcademicGroup.fromJson(data);
  }

  Future<void> deleteGroup(int id) async {
    await apiClient.delete(ApiEndpoints.adminGroup(id));
  }

  Future<PageResult<StudentProfile>> groupStudents(
    int groupId, {
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.adminGroupStudents(groupId),
      queryParameters: {'page': page, 'size': size},
    );
    return PageResult.fromJson(data, StudentProfile.fromJson);
  }
}
