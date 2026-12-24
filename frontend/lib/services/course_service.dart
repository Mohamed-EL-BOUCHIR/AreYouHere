import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/course.dart';
import '../models/page_result.dart';
import '../models/profile.dart';

class CourseService {
  final ApiClient apiClient;

  CourseService(this.apiClient);

  Future<List<Course>> myCourses() async {
    final data = await apiClient.get(ApiEndpoints.myCourses) as List<dynamic>;
    return data
        .map((item) => Course.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  Future<PageResult<Course>> listCourses({
    String? search,
    int? professorId,
    bool? isActive,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.courses,
      queryParameters: {
        'search': search,
        'professor_id': professorId,
        'is_active': isActive,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, Course.fromJson);
  }

  Future<Course> getCourse(int id) async {
    final data = await apiClient.get(ApiEndpoints.course(id)) as Map<String, dynamic>;
    return Course.fromJson(data);
  }

  Future<Course> createCourse({
    required String code,
    required String name,
    String? description,
    int credits = 0,
    bool isActive = true,
    int? professorId,
    int? academicGroupId,
  }) async {
    final payload = <String, dynamic>{
      'code': code,
      'name': name,
      'credits': credits,
      'is_active': isActive,
    };
    if (description != null && description.trim().isNotEmpty) {
      payload['description'] = description.trim();
    }
    if (professorId != null) payload['professor_id'] = professorId;
    if (academicGroupId != null) payload['academic_group_id'] = academicGroupId;
    final data = await apiClient.post(ApiEndpoints.courses, data: payload)
        as Map<String, dynamic>;
    return Course.fromJson(data);
  }

  Future<Course> updateCourse(
    int id, {
    String? code,
    String? name,
    String? description,
    int? credits,
    bool? isActive,
    int? professorId,
    int? academicGroupId,
    bool updateAcademicGroup = false,
  }) async {
    final payload = <String, dynamic>{};
    if (code != null) payload['code'] = code;
    if (name != null) payload['name'] = name;
    if (description != null) payload['description'] = description;
    if (credits != null) payload['credits'] = credits;
    if (isActive != null) payload['is_active'] = isActive;
    if (professorId != null) payload['professor_id'] = professorId;
    if (updateAcademicGroup) {
      payload['academic_group_id'] = academicGroupId;
    } else if (academicGroupId != null) {
      payload['academic_group_id'] = academicGroupId;
    }
    final data = await apiClient.patch(ApiEndpoints.course(id), data: payload)
        as Map<String, dynamic>;
    return Course.fromJson(data);
  }

  Future<void> deleteCourse(int id) async {
    await apiClient.delete(ApiEndpoints.course(id));
  }

  Future<Course> assignProfessor(int courseId, int? professorId) async {
    final data = await apiClient.patch(
      ApiEndpoints.courseProfessor(courseId),
      data: {'professor_id': professorId},
    ) as Map<String, dynamic>;
    return Course.fromJson(data);
  }

  Future<PageResult<StudentProfile>> courseStudents(
    int courseId, {
    int page = 1,
    int size = 100,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.courseStudents(courseId),
      queryParameters: {'page': page, 'size': size},
    );
    return PageResult.fromJson(data, StudentProfile.fromJson);
  }

  Future<PageResult<Enrollment>> courseEnrollments(
    int courseId, {
    int page = 1,
    int size = 100,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.courseEnrollments(courseId),
      queryParameters: {'page': page, 'size': size},
    );
    return PageResult.fromJson(data, Enrollment.fromJson);
  }

  Future<Enrollment> addEnrollment(int courseId, int studentId) async {
    final data = await apiClient.post(
      ApiEndpoints.courseEnrollments(courseId),
      data: {'student_id': studentId},
    ) as Map<String, dynamic>;
    return Enrollment.fromJson(data);
  }

  Future<void> removeEnrollment(int courseId, int studentId) async {
    await apiClient.delete(ApiEndpoints.courseEnrollment(courseId, studentId));
  }
}
