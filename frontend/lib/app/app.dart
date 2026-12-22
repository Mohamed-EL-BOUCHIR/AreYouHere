import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import 'router.dart';
import 'theme.dart';

class AreYouHereApp extends StatefulWidget {
  final AuthProvider authProvider;

  const AreYouHereApp({super.key, required this.authProvider});

  @override
  State<AreYouHereApp> createState() => _AreYouHereAppState();
}

class _AreYouHereAppState extends State<AreYouHereApp> {
  late final _router = createRouter(widget.authProvider);

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();
    return MaterialApp.router(
      title: 'AreYouHere',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeProvider.themeMode,
      routerConfig: _router,
    );
  }
}
