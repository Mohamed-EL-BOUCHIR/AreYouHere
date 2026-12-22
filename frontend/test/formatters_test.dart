import 'package:flutter_test/flutter_test.dart';
import 'package:are_you_here/core/utils/formatters.dart';

void main() {
  group('Formatters', () {
    test('percent keeps backend 0-100 scale', () {
      expect(Formatters.percent(82.5), '82.5 %');
      expect(Formatters.rate(0), '0.0 %');
      expect(Formatters.percent(null), '—');
    });

    test('fraction clamps progress values', () {
      expect(Formatters.fraction(82.5), closeTo(0.825, 1e-9));
      expect(Formatters.fraction(150), 1.0);
      expect(Formatters.fraction(-10), 0.0);
      expect(Formatters.fraction(null), 0.0);
    });

    test('date and time formatting handle missing values', () {
      expect(Formatters.dateFromJson(null), '—');
      expect(Formatters.dateTime(null), '—');
      expect(Formatters.time(null), '—');
      expect(Formatters.time('08:05:00'), '08:05');
    });
  });
}
