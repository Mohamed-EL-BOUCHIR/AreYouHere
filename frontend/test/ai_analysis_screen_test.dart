import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:are_you_here/core/network/api_client.dart';
import 'package:are_you_here/core/storage/token_storage.dart';
import 'package:are_you_here/features/ai/ai_analysis_screen.dart';
import 'package:are_you_here/providers/auth_provider.dart';
import 'package:are_you_here/services/attendance_service.dart';
import 'package:are_you_here/services/auth_service.dart';

void main() {
  testWidgets('AI attendance screen denies non-professor roles', (tester) async {
    final storage = TokenStorage();
    final client = ApiClient(tokenStorage: storage);
    final auth = AuthProvider(
      apiClient: client,
      authService: AuthService(apiClient: client, tokenStorage: storage),
      tokenStorage: storage,
    );
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: auth),
          Provider(create: (_) => AttendanceService(client)),
        ],
        child: const MaterialApp(home: Scaffold(body: AiAnalysisScreen())),
      ),
    );
    expect(find.text('Accès réservé aux professeurs'), findsOneWidget);
    expect(find.text('Présence intelligente'), findsNothing);
  });
}
