class Formatters {
  static DateTime? parseDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    return DateTime.tryParse(value.toString());
  }

  static DateTime? parseDateTime(dynamic value) => parseDate(value);

  static String date(DateTime? value) {
    if (value == null) return '—';
    final local = value.toLocal();
    return '${twoDigits(local.day)}/${twoDigits(local.month)}/${local.year}';
  }

  static String dateFromJson(dynamic value) => date(parseDate(value));

  static String dateTime(dynamic value) {
    final parsed = parseDateTime(value);
    if (parsed == null) return '—';
    final local = parsed.toLocal();
    return '${date(local)} ${twoDigits(local.hour)}:${twoDigits(local.minute)}';
  }

  static String time(String? value) {
    if (value == null || value.isEmpty) return '—';
    final parts = value.split(':');
    if (parts.length >= 2) return '${parts[0]}:${parts[1]}';
    return value;
  }

  static String percent(num? value) {
    if (value == null) return '—';
    return '${value.toStringAsFixed(1)} %';
  }

  static String rate(num? value) => percent(value);

  static double fraction(num? value) {
    if (value == null) return 0;
    return (value / 100).clamp(0.0, 1.0);
  }

  static String twoDigits(int value) => value.toString().padLeft(2, '0');

  static String initials(String firstName, String lastName) {
    final first = firstName.trim().isEmpty ? '' : firstName.trim()[0];
    final last = lastName.trim().isEmpty ? '' : lastName.trim()[0];
    final result = '$first$last'.toUpperCase();
    return result.isEmpty ? '?' : result;
  }
}
