import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/models/user_model.dart';
import '../../logic/auth_cubit.dart';
import '../../logic/auth_state.dart';
import 'profile_photo_picker.dart';

/// Shared Profile tab for teacher and student (name, email, role and
/// student details), with a clearly labelled log-out button.
class ProfileView extends StatelessWidget {
  final UserModel user;

  const ProfileView({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    // Rebuild with the freshest profile (e.g. after a photo change).
    final authState = context.watch<AuthCubit>().state;
    final user = authState is Authenticated ? authState.user : this.user;
    final isTeacher = user.role == UserRole.teacher;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Center(
          child: ProfilePhotoPicker(
            initialPhotoBase64: user.photoBase64,
            displayName: user.name,
            isTeacher: isTeacher,
            onPhotoSelected: (photo) =>
                context.read<AuthCubit>().updateProfilePhoto(user, photo),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          user.name,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          isTeacher ? 'Teacher' : 'Student',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 15),
        ),
        const SizedBox(height: 24),
        _row(Icons.email_outlined, 'Email', user.email),
        _row(Icons.badge_outlined, 'Role', isTeacher ? 'Teacher' : 'Student'),
        if (!isTeacher && (user.studentCode ?? '').isNotEmpty)
          _row(Icons.pin_outlined, 'Student Code', user.studentCode!),
        if (!isTeacher && (user.academicYear ?? '').isNotEmpty)
          _row(
            Icons.calendar_today_outlined,
            'Academic Year',
            user.academicYear!,
          ),
        if (!isTeacher && (user.department ?? '').isNotEmpty)
          _row(Icons.domain_outlined, 'Department', user.department!),
        const SizedBox(height: 32),
        SizedBox(
          height: 52,
          child: OutlinedButton.icon(
            onPressed: () => context.read<AuthCubit>().logout(),
            icon: const Icon(Icons.logout, color: AppColors.error),
            label: const Text(
              'Log Out',
              style: TextStyle(
                color: AppColors.error,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: AppColors.error),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(IconData icon, String label, String value) {
    return Card(
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        leading: Icon(icon, color: AppColors.primary),
        title: Text(
          label,
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        subtitle: Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
