import '../core/network/api_client.dart';
import '../core/network/api_endpoints.dart';
import '../models/app_notification.dart';
import '../models/page_result.dart';

class NotificationService {
  final ApiClient apiClient;

  NotificationService(this.apiClient);

  Future<PageResult<AppNotification>> list({
    bool? unreadOnly,
    int page = 1,
    int size = 20,
  }) async {
    final data = await apiClient.get(
      ApiEndpoints.notifications,
      queryParameters: {
        'unread_only': unreadOnly,
        'page': page,
        'size': size,
      },
    );
    return PageResult.fromJson(data, AppNotification.fromJson);
  }

  Future<PageResult<AppNotification>> unread({int page = 1, int size = 20}) async {
    final data = await apiClient.get(
      ApiEndpoints.unreadNotifications,
      queryParameters: {'page': page, 'size': size},
    );
    return PageResult.fromJson(data, AppNotification.fromJson);
  }

  Future<int> unreadCount() async {
    final data = await apiClient.get(ApiEndpoints.unreadNotificationsCount)
        as Map<String, dynamic>;
    return (data['unread_count'] as num? ?? 0).toInt();
  }

  Future<AppNotification> markRead(int id) async {
    final data = await apiClient.patch(ApiEndpoints.markNotificationRead(id))
        as Map<String, dynamic>;
    return AppNotification.fromJson(data);
  }

  Future<void> markAllRead() async {
    await apiClient.patch(ApiEndpoints.readAllNotifications);
  }

  Future<void> delete(int id) async {
    await apiClient.delete(ApiEndpoints.notification(id));
  }
}
