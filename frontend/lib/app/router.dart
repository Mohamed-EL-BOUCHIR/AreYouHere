import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/administration/account_form_screen.dart';
import '../features/administration/accounts_screen.dart';
import '../features/administration/admin_dashboard_screen.dart';
import '../features/administration/group_detail_screen.dart';
import '../features/administration/groups_screen.dart';
import '../features/ai/ai_analysis_screen.dart';
import '../features/authentication/login_screen.dart';
import '../features/authentication/splash_screen.dart';
import '../features/complaints/justification_create_screen.dart';
import '../features/complaints/justification_detail_screen.dart';
import '../features/complaints/justifications_screen.dart';
import '../features/courses/course_detail_screen.dart';
import '../features/courses/course_form_screen.dart';
import '../features/courses/courses_screen.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/professors/professor_home_screen.dart';
import '../features/professors/session_detail_screen.dart';
import '../features/professors/session_form_screen.dart';
import '../features/professors/sessions_screen.dart';
import '../features/professors/speech_test_screen.dart';
import '../features/professors/voice_roll_call_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/student/student_attendance_screen.dart';
import '../features/student/student_home_screen.dart';
import '../models/attendance.dart';
import '../models/course.dart';
import '../models/user.dart';
import '../providers/auth_provider.dart';
import '../widgets/app_shell.dart';

GoRouter createRouter(AuthProvider authProvider) {
  return GoRouter(
    initialLocation: '/',
    refreshListenable: authProvider,
    redirect: (context, state) {
      final location = state.matchedLocation;
      final isSplash = location == '/';
      final isLogin = location == '/login';
      final status = authProvider.status;
      if (status == AuthStatus.initial || status == AuthStatus.loading) {
        return isSplash ? null : '/';
      }
      if (!authProvider.isAuthenticated || authProvider.user == null) {
        return isLogin ? null : '/login';
      }
      final role = authProvider.user!.role;
      final home = _homeFor(role);
      if (isSplash || isLogin) return home;
      if (location == '/profile' || location == '/notifications') return null;
      if (!location.startsWith(home)) return home;
      return null;
    },
    routes: [
      GoRoute(path: '/', builder: (context, state) => const SplashScreen()),
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/profile',
        builder: (context, state) => const ProfileScreen(),
      ),
      GoRoute(
        path: '/notifications',
        builder: (context, state) =>
            const NotificationsScreen(standalone: true),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => RoleShell(
          navigationShell: navigationShell,
          titles: const [
            'Étudiant',
            'Cours',
            'Mes présences',
            'Réclamations',
            'Notifications',
          ],
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Accueil',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Cours',
            ),
            NavigationDestination(
              icon: Icon(Icons.fact_check_outlined),
              selectedIcon: Icon(Icons.fact_check),
              label: 'Présences',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Réclamations',
            ),
            NavigationDestination(
              icon: Icon(Icons.notifications_outlined),
              selectedIcon: Icon(Icons.notifications),
              label: 'Notifications',
            ),
          ],
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student',
                builder: (context, state) => const StudentHomeScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student/courses',
                builder: (context, state) => const CoursesScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => CourseDetailScreen(
                      courseId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student/attendance',
                builder: (context, state) => const StudentAttendanceScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student/complaints',
                builder: (context, state) => const JustificationsScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => JustificationCreateScreen(
                      initialRecord: state.extra is AttendanceRecord
                          ? state.extra as AttendanceRecord
                          : null,
                    ),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => JustificationDetailScreen(
                      justificationId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/student/notifications',
                builder: (context, state) =>
                    const NotificationsScreen(standalone: false),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => RoleShell(
          navigationShell: navigationShell,
          titles: const [
            'Professeur',
            'Cours',
            'Séances',
            'Réclamations',
            'Présence intelligente',
          ],
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Accueil',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Cours',
            ),
            NavigationDestination(
              icon: Icon(Icons.event_note_outlined),
              selectedIcon: Icon(Icons.event_note),
              label: 'Séances',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Réclamations',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome),
              label: 'Présence IA',
            ),
          ],
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/professor',
                builder: (context, state) => const ProfessorHomeScreen(),
                routes: [
                  GoRoute(
                    path: 'speech-test',
                    builder: (context, state) => const SpeechTestScreen(),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/professor/courses',
                builder: (context, state) => const CoursesScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => const CourseFormScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => CourseDetailScreen(
                      courseId: int.parse(state.pathParameters['id']!),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (context, state) => CourseFormScreen(
                          course: state.extra is Course
                              ? state.extra as Course
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
                      StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/professor/sessions',
                  builder: (context, state) => const SessionsScreen(),
                  routes: [
                    GoRoute(
                      path: 'new',
                      builder: (context, state) => const SessionFormScreen(),
                    ),
                    GoRoute(
                      path: ':id',
                      builder: (context, state) => SessionDetailScreen(
                        sessionId: int.parse(state.pathParameters['id']!),
                      ),
                      routes: [
                        GoRoute(
                          path: 'voice-roll-call',
                          builder: (context, state) => VoiceRollCallScreen(
                            sessionId: int.parse(state.pathParameters['id']!),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/professor/complaints',
                builder: (context, state) => const JustificationsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => JustificationDetailScreen(
                      justificationId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/professor/ai',
                builder: (context, state) => const AiAnalysisScreen(),
              ),
            ],
          ),
        ],
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) => RoleShell(
          navigationShell: navigationShell,
          titles: const [
            'Administration',
            'Comptes',
            'Cours',
            'Groupes',
            'Réclamations',
          ],
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.insights_outlined),
              selectedIcon: Icon(Icons.insights),
              label: 'Tableau de bord',
            ),
            NavigationDestination(
              icon: Icon(Icons.people_outline),
              selectedIcon: Icon(Icons.people),
              label: 'Comptes',
            ),
            NavigationDestination(
              icon: Icon(Icons.menu_book_outlined),
              selectedIcon: Icon(Icons.menu_book),
              label: 'Cours',
            ),
            NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups),
              label: 'Groupes',
            ),
            NavigationDestination(
              icon: Icon(Icons.assignment_outlined),
              selectedIcon: Icon(Icons.assignment),
              label: 'Réclamations',
            ),
          ],
        ),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin',
                builder: (context, state) => const AdminDashboardScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/accounts',
                builder: (context, state) => const AccountsScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) {
                      final role = state.uri.queryParameters['role'];
                      return AccountFormScreen(
                        initialRole: role == 'professor'
                            ? Role.professor
                            : Role.student,
                      );
                    },
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => AccountFormScreen(
                      userId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/courses',
                builder: (context, state) => const CoursesScreen(),
                routes: [
                  GoRoute(
                    path: 'new',
                    builder: (context, state) => const CourseFormScreen(),
                  ),
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => CourseDetailScreen(
                      courseId: int.parse(state.pathParameters['id']!),
                    ),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        builder: (context, state) => CourseFormScreen(
                          course: state.extra is Course
                              ? state.extra as Course
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/groups',
                builder: (context, state) => const GroupsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => GroupDetailScreen(
                      groupId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/admin/complaints',
                builder: (context, state) => const JustificationsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    builder: (context, state) => JustificationDetailScreen(
                      justificationId: int.parse(state.pathParameters['id']!),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ],
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page introuvable')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 48),
            const SizedBox(height: 12),
            const Text('Page introuvable'),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => context.go('/'),
              child: const Text('Retour à l’accueil'),
            ),
          ],
        ),
      ),
    ),
  );
}

String _homeFor(Role role) {
  switch (role) {
    case Role.student:
      return '/student';
    case Role.professor:
      return '/professor';
    case Role.admin:
      return '/admin';
  }
}
