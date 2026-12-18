enum UserRole { teacher, student }

class UserModel {
  final String uid;
  final String name;
  final String email;
  final UserRole role;

  /// Small profile photo stored as base64 in Firestore (Firebase
  /// Storage is not enabled on this project). Null = no photo.
  final String? photoBase64;

  final String? studentCode;
  final String? academicYear;
  final String? department;

  UserModel({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.photoBase64,
    this.studentCode,
    this.academicYear,
    this.department,
  });

  factory UserModel.fromMap(Map<String, dynamic> map, String documentId) {
    return UserModel(
      uid: documentId,
      name: map['name'] ?? '',
      email: map['email'] ?? '',
      role: (map['role'] == 'teacher') ? UserRole.teacher : UserRole.student,
      photoBase64: map['photoBase64'] as String?,
      studentCode: map['studentCode'],
      academicYear: map['academicYear'],
      department: map['department'],
    );
  }

  Map<String, dynamic> toMap() {
    final data = <String, dynamic>{
      'uid': uid,
      'name': name,
      'email': email,
      'role': role == UserRole.teacher ? 'teacher' : 'student',
    };

    if (photoBase64 != null && photoBase64!.isNotEmpty) {
      data['photoBase64'] = photoBase64;
    }
    if (role == UserRole.student) {
      data['studentCode'] = studentCode;
      data['academicYear'] = academicYear;
      data['department'] = department;
    }
    return data;
  }

  UserModel copyWith({String? photoBase64}) {
    return UserModel(
      uid: uid,
      name: name,
      email: email,
      role: role,
      photoBase64: photoBase64 ?? this.photoBase64,
      studentCode: studentCode,
      academicYear: academicYear,
      department: department,
    );
  }
}
