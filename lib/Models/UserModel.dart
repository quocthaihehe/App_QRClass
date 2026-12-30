enum UserRole { student, lecturer }

class UserModel {
  String id = '';
  String name = '';
  String email = '';
  String code = '';
  UserRole role = UserRole.student;
  String department = '';

  UserModel();

  factory UserModel.fromJson(Map<String, dynamic> json) {
    UserModel user = UserModel();
    user.id = json['id'];
    user.name = json['name'];
    user.email = json['email'];
    user.code = json['code'];
    user.role = UserRole.values.byName(json['role']);
    if (json['department'] != null) {
      user.department = json['department'];
    }
    return user;
  }

  bool get isStudent {
    return role == UserRole.student;
  }

  String get firstName {
    return name.trim().split(' ').last;
  }

  String get initials {
    List<String> words = name.trim().split(RegExp(r'\s+'));
    if (words.last == '') return '?';
    if (words.length == 1) return words[0][0].toUpperCase();
    String middle = words[words.length - 2];
    return (middle[0] + words.last[0]).toUpperCase();
  }
}
