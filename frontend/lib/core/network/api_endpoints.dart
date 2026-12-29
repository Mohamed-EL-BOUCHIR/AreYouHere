class ApiEndpoints {
  static const String login = 'auth/login';
  static const String refresh = 'auth/refresh';
  static const String logout = 'auth/logout';
  static const String me = 'auth/me';
  static const String changePassword = 'auth/change-password';
  static const String myPhoto = 'auth/me/photo';

  static const String studentProfile = 'students/me';
  static const String professorProfile = 'professors/me';

  static const String adminDashboard = 'admin/dashboard';
  static const String adminUsers = 'admin/users';
  static const String adminGroups = 'admin/groups';
  static String adminUser(int id) => 'admin/users/$id';
  static String adminUserPhoto(int id) => 'admin/users/$id/photo';
  static String adminUserActivate(int id) => 'admin/users/$id/activate';
  static String adminUserDeactivate(int id) => 'admin/users/$id/deactivate';
  static String adminGroup(int id) => 'admin/groups/$id';
  static String adminGroupStudents(int id) => 'admin/groups/$id/students';

  static const String courses = 'courses';
  static const String myCourses = 'courses/mine';
  static String course(int id) => 'courses/$id';
  static String courseProfessor(int id) => 'courses/$id/professor';
  static String courseStudents(int id) => 'courses/$id/students';
  static String courseEnrollments(int id) => 'courses/$id/enrollments';
  static String courseEnrollment(int courseId, int studentId) =>
      'courses/$courseId/enrollments/$studentId';

  static const String attendanceSessions = 'attendance/sessions';
  static String attendanceSession(int id) => 'attendance/sessions/$id';
  static String sessionVideo(int id) => 'attendance/sessions/$id/video';
  static String startSession(int id) => 'attendance/sessions/$id/start';
  static String closeSession(int id) => 'attendance/sessions/$id/close';
  static String cancelSession(int id) => 'attendance/sessions/$id/cancel';
  static String sessionRecords(int id) => 'attendance/sessions/$id/records';
  static const String attendanceRecords = 'attendance/records';
  static String attendanceRecord(int id) => 'attendance/records/$id';
  static const String attendanceStats = 'attendance/stats';
  static const String myAttendance = 'attendance/me';
  static const String myPresences = 'attendance/me/presences';
  static const String myAbsences = 'attendance/me/absences';
  static const String myLates = 'attendance/me/lates';
  static const String myAttendanceStats = 'attendance/me/stats';

  static const String justifications = 'justifications';
  static const String myJustifications = 'justifications/me';
  static String justification(int id) => 'justifications/$id';
  static String reviewJustification(int id) => 'justifications/$id/review';
  static String justificationDocument(int id) => 'justifications/$id/document';

  static const String notifications = 'notifications';
  static const String unreadNotifications = 'notifications/unread';
  static const String unreadNotificationsCount = 'notifications/unread/count';
  static const String readAllNotifications = 'notifications/read-all';
  static String markNotificationRead(int id) => 'notifications/$id/read';
  static String notification(int id) => 'notifications/$id';

  static const String analyzeVideo = 'ai/analyze-video';
}
