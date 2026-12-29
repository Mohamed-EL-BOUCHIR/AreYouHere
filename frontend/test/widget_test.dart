import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:are_you_here/core/network/api_client.dart';
import 'package:are_you_here/core/storage/token_storage.dart';
import 'package:are_you_here/features/authentication/login_screen.dart';
import 'package:are_you_here/providers/auth_provider.dart';
import 'package:are_you_here/services/auth_service.dart';

void main() {
  testWidgets('Login screen renders form', (WidgetTester tester) async {
    final storage = TokenStorage();
    final client = ApiClient(tokenStorage: storage);
    final auth = AuthProvider(
      apiClient: client,
      authService: AuthService(apiClient: client, tokenStorage: storage),
      tokenStorage: storage,
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<AuthProvider>.value(
        value: auth,
        child: const MaterialApp(home: LoginScreen()),
      ),
    );
    expect(find.text('AreYouHere'), findsOneWidget);
    expect(find.text('Connectez-vous à votre espace'), findsOneWidget);
    expect(find.text('Se connecter'), findsOneWidget);
  });
}
