import 'package:flutter/material.dart';
import 'models/user_model.dart';
import 'screens/admin/admin_dashboard_screen.dart';
import 'screens/login_screen.dart';
import 'screens/prof/prof_home_screen.dart';
import 'screens/student/student_absences_screen.dart';
import 'services/app_repository.dart';
import 'theme/one_dark_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const AreYouHereApp());
}

class AreYouHereApp extends StatelessWidget {
  const AreYouHereApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeNotifier,
      builder: (context, currentThemeMode, child) {
        return MaterialApp(
          title: 'AreYouHere',
          debugShowCheckedModeBanner: false,
          theme: OneDarkTheme.lightTheme,
          darkTheme: OneDarkTheme.darkTheme,
          themeMode: currentThemeMode,
          // The custom light/dark themes are not fully lerp-compatible, so
          // switch instantly instead of animating and throwing during the
          // transition.
          themeAnimationDuration: Duration.zero,
          home: const RootAuthRouter(),
        );
      },
    );
  }
}

class RootAuthRouter extends StatefulWidget {
  const RootAuthRouter({super.key});

  @override
  State<RootAuthRouter> createState() => _RootAuthRouterState();
}

class _RootAuthRouterState extends State<RootAuthRouter> {
  final AppRepository _repo = AppRepository();

  void _onLogout() async {
    await _repo.logout();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser?>(
      stream: _repo.authStateChanges,
      initialData: _repo.currentUser,
      builder: (context, snapshot) {
        final user = snapshot.data;

        if (user == null) {
          return KeyedSubtree(
            key: const ValueKey('login_screen'),
            child: LoginScreen(
              onLoginSuccess: () {
                if (mounted) {
                  setState(() {});
                }
              },
            ),
          );
        }

        switch (user.role) {
          case UserRole.ADMIN:
            return KeyedSubtree(
              key: ValueKey('admin_${user.uid}'),
              child: AdminDashboardScreen(onLogout: _onLogout),
            );
          case UserRole.PROF:
            return KeyedSubtree(
              key: ValueKey('prof_${user.uid}'),
              child: ProfHomeScreen(profUser: user, onLogout: _onLogout),
            );
          case UserRole.ETUDIANT:
            return KeyedSubtree(
              key: ValueKey('student_${user.uid}'),
              child: StudentAbsencesScreen(studentUser: user, onLogout: _onLogout),
            );
        }
      },
    );
  }
}
