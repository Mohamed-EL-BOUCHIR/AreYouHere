class Course {
  final int id;
  final String code;
  final String name;
  final String? description;
  final int credits;
  final bool isActive;
  final int? professorId;
  final String? professorName;
  final int? academicGroupId;
  final String? academicGroupName;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const Course({
    required this.id,
    required this.code,
    required this.name,
    this.description,
    required this.credits,
    required this.isActive,
    this.professorId,
    this.professorName,
    this.academicGroupId,
    this.academicGroupName,
    this.createdAt,
    this.updatedAt,
  });

  factory Course.fromJson(Map<String, dynamic> json) {
    return Course(
      id: (json['id'] as num).toInt(),
      code: json['code'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String?,
      credits: (json['credits'] as num? ?? 0).toInt(),
      isActive: json['is_active'] as bool? ?? true,
      professorId: (json['professor_id'] as num?)?.toInt(),
      professorName: json['professor_name'] as String?,
      academicGroupId: (json['academic_group_id'] as num?)?.toInt(),
      academicGroupName: json['academic_group_name'] as String?,
      createdAt: _parseDate(json['created_at']),
      updatedAt: _parseDate(json['updated_at']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}
