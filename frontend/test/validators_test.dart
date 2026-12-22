import 'package:flutter_test/flutter_test.dart';
import 'package:are_you_here/core/utils/validators.dart';

void main() {
  group('Validators', () {
    test('email accepts valid addresses', () {
      expect(Validators.email('student@example.com'), isNull);
    });

    test('email rejects invalid addresses', () {
      expect(Validators.email('not-an-email'), 'Adresse email invalide.');
      expect(Validators.email(' '), 'L’email est requis.');
    });

    test('password enforces length', () {
      expect(Validators.password('short'), isNotNull);
      expect(Validators.password('long-enough'), isNull);
      expect(Validators.password('', required: false), isNull);
    });

    test('numberRange validates bounds', () {
      expect(
        Validators.numberRange('0', min: 1, max: 20),
        'Ce champ doit être supérieur ou égal à 1.',
      );
      expect(Validators.numberRange('abc', min: 1), isNotNull);
      expect(Validators.numberRange('10', min: 1, max: 20), isNull);
    });
  });
}
