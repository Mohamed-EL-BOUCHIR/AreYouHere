import 'package:flutter_test/flutter_test.dart';
import 'package:are_you_here/main.dart';
import 'package:are_you_here/screens/login_screen.dart';

void main() {
  testWidgets('App smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const AreYouHereApp());
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Sign in'), findsNWidgets(2));
    expect(find.text('Welcome back to Attendance'), findsOneWidget);
  });
}
