import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app/app.dart';
import 'core/network/api_client.dart';
import 'core/storage/token_storage.dart';
import 'providers/auth_provider.dart';
import 'providers/data_sync_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/theme_provider.dart';
import 'services/admin_service.dart';
import 'services/ai_service.dart';
import 'services/attendance_service.dart';
import 'services/auth_service.dart';
import 'services/course_service.dart';
import 'services/justification_service.dart';
import 'services/notification_service.dart';
import 'services/profile_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final themeProvider = ThemeProvider();
  await themeProvider.load();

  final tokenStorage = TokenStorage();
  final dataSyncProvider = DataSyncProvider.instance;
  final apiClient = ApiClient(tokenStorage: tokenStorage);
  final authService = AuthService(
    apiClient: apiClient,
    tokenStorage: tokenStorage,
  );
  final notificationService = NotificationService(apiClient);
  final notificationProvider = NotificationProvider(notificationService);
  final authProvider = AuthProvider(
    apiClient: apiClient,
    authService: authService,
    tokenStorage: tokenStorage,
  );

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider.value(value: themeProvider),
        ChangeNotifierProvider.value(value: notificationProvider),
        ChangeNotifierProvider.value(value: dataSyncProvider),
        Provider.value(value: tokenStorage),
        Provider.value(value: apiClient),
        Provider.value(value: authService),
        Provider(create: (_) => ProfileService(apiClient)),
        Provider(create: (_) => CourseService(apiClient)),
        Provider(create: (_) => AttendanceService(apiClient)),
        Provider(create: (_) => JustificationService(apiClient)),
        Provider.value(value: notificationService),
        Provider(create: (_) => AiService(apiClient)),
        Provider(create: (_) => AdminService(apiClient)),
      ],
      child: AreYouHereApp(authProvider: authProvider),
    ),
  );

  authProvider.initialize();
}
