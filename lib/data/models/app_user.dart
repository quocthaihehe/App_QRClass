/// Vai trò: sinh viên hoặc giảng viên.
enum UserRole { student, lecturer }

/// Một người dùng của app.
class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.code,
    required this.role,
    this.department = 'Khoa Công nghệ thông tin',
  });

  final String id; // id trong cơ sở dữ liệu, ví dụ "sv1"
  final String name; // họ và tên
  final String email; // email đăng nhập
  final String code; // mã sinh viên hoặc mã giảng viên
  final UserRole role; // vai trò
  final String department; // khoa

  bool get isStudent => role == UserRole.student;

  /// Tên gọi, là từ cuối của họ tên: "Nguyễn Quốc Thái" -> "Thái".
  String get firstName => name.split(' ').last;

  /// Chữ cái đầu của hai từ cuối, hiện trong ảnh đại diện: "Nguyễn Quốc Thái" -> "QT".
  String get initials {
    final words = name.split(' '); // tách họ tên thành từng từ
    if (words.length == 1) return words.first[0]; // tên chỉ có một từ
    return words[words.length - 2][0] + words.last[0];
  }
}
