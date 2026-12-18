import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/user_model.dart';

/// Repository layer for authentication (MVVM + Repository, FR9).
/// Firebase services are injected through the constructor so the
/// ViewModel can be tested with a hand-written fake (P7).
/// Thrown when an account signs in through the wrong role entry
/// (e.g. a student account through "I am a Teacher").
class RoleMismatchException implements Exception {
  final String message;
  const RoleMismatchException(this.message);
  @override
  String toString() => message;
}

class AuthRepository {
  final FirebaseAuth? _injectedAuth;
  final FirebaseFirestore? _injectedFirestore;

  AuthRepository({FirebaseAuth? auth, FirebaseFirestore? firestore})
    : _injectedAuth = auth,
      _injectedFirestore = firestore;

  FirebaseAuth get _auth => _injectedAuth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore =>
      _injectedFirestore ?? FirebaseFirestore.instance;

  /// Profile of the currently signed-in user, or null (FR1).
  Future<UserModel?> currentUserProfile() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return null;
    final doc = await _firestore.collection('users').doc(currentUser.uid).get();
    if (!doc.exists) return null;
    return UserModel.fromMap(doc.data()!, doc.id);
  }

  Future<UserModel> registerStudent({
    required String name,
    required String email,
    required String password,
    required String studentCode,
    required String academicYear,
    required String department,
    String? photoBase64,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final userName = name.trim().isEmpty ? 'Name' : name.trim();

    final user = UserModel(
      uid: credential.user!.uid,
      name: userName,
      email: email.trim(),
      role: UserRole.student,
      studentCode: studentCode.trim(),
      academicYear: academicYear,
      department: department,
      photoBase64: photoBase64,
    );

    await _firestore.collection('users').doc(user.uid).set(user.toMap());
    return user;
  }

  Future<UserModel> registerTeacher({
    required String name,
    required String email,
    required String password,
    String? photoBase64,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final user = UserModel(
      uid: credential.user!.uid,
      name: name.trim(),
      email: email.trim(),
      role: UserRole.teacher,
      photoBase64: photoBase64,
    );

    await _firestore.collection('users').doc(user.uid).set(user.toMap());
    return user;
  }

  /// Signs in only if the account's stored role matches the role the
  /// user chose on the role screen. On mismatch the user is signed
  /// back out immediately and a clear error is thrown, so a student
  /// account can never enter through the Teacher entry (or vice versa).
  Future<UserModel> login({
    required String email,
    required String password,
    required UserRole expectedRole,
  }) async {
    final credential = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );

    final doc = await _firestore
        .collection('users')
        .doc(credential.user!.uid)
        .get();
    if (!doc.exists) {
      await _auth.signOut();
      throw Exception("User data does not exist in the database.");
    }

    final user = UserModel.fromMap(doc.data()!, doc.id);
    if (user.role != expectedRole) {
      await _auth.signOut();
      throw RoleMismatchException(
        expectedRole == UserRole.teacher
            ? 'This is a student account. Please sign in from '
                  '"I am a Student".'
            : 'This is a teacher account. Please sign in from '
                  '"I am a Teacher".',
      );
    }
    return user;
  }

  /// Updates only the profile photo of the signed-in user's own
  /// document (rules allow changing `photoBase64` and nothing else).
  Future<UserModel> updateProfilePhoto(
    UserModel user,
    String photoBase64,
  ) async {
    await _firestore.collection('users').doc(user.uid).update({
      'photoBase64': photoBase64,
    });
    return user.copyWith(photoBase64: photoBase64);
  }

  Future<void> logout() async {
    await _auth.signOut();
  }
}
