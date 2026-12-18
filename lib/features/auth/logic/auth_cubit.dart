import 'package:flutter_bloc/flutter_bloc.dart';
import '../data/models/user_model.dart';
import '../data/repositories/auth_repository.dart';
import 'auth_state.dart';

class AuthCubit extends Cubit<AuthState> {
  final AuthRepository _authRepository;

  AuthCubit(this._authRepository) : super(AuthInitial());

  Future<void> checkAuthStatus() async {
    emit(AuthLoading());
    try {
      // Repository does the Firebase work; the ViewModel only holds
      // state (MVVM + Repository, FR9).
      final user = await _authRepository.currentUserProfile();
      if (user != null) {
        emit(Authenticated(user));
      } else {
        emit(Unauthenticated());
      }
    } catch (e) {
      emit(Unauthenticated());
    }
  }

  Future<void> login(
    String email,
    String password,
    UserRole expectedRole,
  ) async {
    emit(AuthLoading());
    try {
      final user = await _authRepository.login(
        email: email,
        expectedRole: expectedRole,
        password: password,
      );
      emit(Authenticated(user));
    } on RoleMismatchException catch (e) {
      emit(AuthError(e.message));
    } catch (e) {
      emit(AuthError("Login Failed: make sure the data is correct"));
    }
  }

  Future<void> registerStudent({
    required String name,
    required String email,
    required String password,
    required String studentCode,
    required String academicYear,
    required String department,
    String? photoBase64,
  }) async {
    emit(AuthLoading());
    try {
      final user = await _authRepository.registerStudent(
        name: name,
        email: email,
        password: password,
        studentCode: studentCode,
        academicYear: academicYear,
        department: department,
        photoBase64: photoBase64,
      );
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  Future<void> registerTeacher({
    required String name,
    required String email,
    required String password,
    String? photoBase64,
  }) async {
    emit(AuthLoading());
    try {
      final user = await _authRepository.registerTeacher(
        name: name,
        email: email,
        photoBase64: photoBase64,
        password: password,
      );
      emit(Authenticated(user));
    } catch (e) {
      emit(AuthError(e.toString()));
    }
  }

  /// Saves a new profile photo and refreshes the authenticated user
  /// so the Profile tab shows it immediately.
  Future<void> updateProfilePhoto(UserModel user, String photoBase64) async {
    try {
      final updated = await _authRepository.updateProfilePhoto(
        user,
        photoBase64,
      );
      emit(Authenticated(updated));
    } catch (e) {
      emit(AuthError('Could not save the photo. Try again.'));
      // Keep the user signed in with their previous profile.
      emit(Authenticated(user));
    }
  }

  Future<void> logout() async {
    emit(AuthLoading());
    await _authRepository.logout();
    emit(Unauthenticated());
  }
}
