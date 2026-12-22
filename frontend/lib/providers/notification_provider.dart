import 'package:flutter/foundation.dart';

import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationService _service;

  int _unreadCount = 0;
  bool _loading = false;

  NotificationProvider(this._service);

  int get unreadCount => _unreadCount;
  bool get loading => _loading;

  Future<void> refresh() async {
    if (_loading) return;
    _loading = true;
    try {
      final count = await _service.unreadCount();
      _unreadCount = count < 0 ? 0 : count;
    } catch (_) {
      // Keep the last known count when the refresh fails.
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  void reset() {
    _unreadCount = 0;
    notifyListeners();
  }
}
