class Validators {
  static final RegExp _emailRegex = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  static String? required(String? value, {String field = 'Ce champ'}) {
    if (value == null || value.trim().isEmpty) {
      return '$field est requis.';
    }
    return null;
  }

  static String? email(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'L’email est requis.';
    }
    if (!_emailRegex.hasMatch(value.trim())) {
      return 'Adresse email invalide.';
    }
    return null;
  }

  static String? password(String? value, {bool required = true}) {
    if (value == null || value.isEmpty) {
      return required ? 'Le mot de passe est requis.' : null;
    }
    if (value.length < 8) {
      return 'Le mot de passe doit contenir au moins 8 caractères.';
    }
    if (value.length > 128) {
      return 'Le mot de passe est trop long.';
    }
    return null;
  }

  static String? minLength(String? value, int length, {String field = 'Ce champ'}) {
    if (value == null || value.trim().isEmpty) {
      return '$field est requis.';
    }
    if (value.trim().length < length) {
      return '$field doit contenir au moins $length caractères.';
    }
    return null;
  }

  static String? numberRange(String? value, {required int min, int? max, String field = 'Ce champ'}) {
    if (value == null || value.trim().isEmpty) {
      return '$field est requis.';
    }
    final parsed = int.tryParse(value.trim());
    if (parsed == null) return '$field doit être un nombre entier.';
    if (parsed < min) return '$field doit être supérieur ou égal à $min.';
    if (max != null && parsed > max) return '$field doit être inférieur ou égal à $max.';
    return null;
  }
}
