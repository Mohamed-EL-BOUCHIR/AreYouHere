enum Role {
  admin,
  professor,
  student;

  static Role fromJson(String? value) {
    switch ((value ?? '').toUpperCase()) {
      case 'ADMIN':
        return Role.admin;
      case 'PROFESSOR':
      case 'PROF':
        return Role.professor;
      case 'STUDENT':
      case 'ETUDIANT':
      default:
        return Role.student;
    }
  }

  String get apiValue {
    switch (this) {
      case Role.admin:
        return 'ADMIN';
      case Role.professor:
        return 'PROFESSOR';
      case Role.student:
        return 'STUDENT';
    }
  }
}

class UserModel {
  final int id;
  final String email;
  final String firstName;
  final String lastName;
  final String fullName;
  final String? photoPath;
  final Role role;
  final bool isActive;
  final DateTime? lastLoginAt;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserModel({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    required this.role,
    required this.isActive,
    this.photoPath,
    this.lastLoginAt,
    this.createdAt,
    this.updatedAt,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: (json['id'] as num).toInt(),
      email: json['email'] as String? ?? '',
      firstName: json['first_name'] as String? ?? '',
      lastName: json['last_name'] as String? ?? '',
      fullName: json['full_name'] as String? ??
          '${json['first_name'] ?? ''} ${json['last_name'] ?? ''}'.trim(),
      photoPath: json['photo_path'] as String?,
      role: Role.fromJson(json['role'] as String?),
      isActive: json['is_active'] as bool? ?? true,
      lastLoginAt: _parseDate(json['last_login_at']),
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}

class AuthTokens {
  final String accessToken;
  final String refreshToken;
  final String tokenType;
  final int expiresIn;

  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
    required this.tokenType,
    required this.expiresIn,
  });

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    return AuthTokens(
      accessToken: json['access_token'] as String,
      refreshToken: json['refresh_token'] as String,
      tokenType: json['token_type'] as String? ?? 'bearer',
      expiresIn: (json['expires_in'] as num? ?? 0).toInt(),
    );
  }
}
