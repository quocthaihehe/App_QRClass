enum UserRole { student, lecturer }

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.code,
    required this.role,
    required this.department,
  });

  final String id;
  final String name;
  final String email;
  final String code;
  final UserRole role;
  final String department;

  bool get isStudent => role == UserRole.student;

  factory AppUser.fromJson(Map<String, dynamic> j) => AppUser(
        id: j['id'] as String,
        name: j['name'] as String,
        email: j['email'] as String,
        code: j['code'] as String,
        role: UserRole.values.byName(j['role'] as String),
        department: (j['department'] as String?) ?? '',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'code': code,
        'role': role.name,
        'department': department,
      };

  /// Hai chữ cái đầu của hai từ cuối, ví dụ "Quốc Thái" -> "QT".
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts[parts.length - 2][0] + parts.last[0]).toUpperCase();
  }

  String get firstName {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.isEmpty ? name : parts.last;
  }
}
