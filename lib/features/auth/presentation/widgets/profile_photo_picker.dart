import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../data/services/profile_photo_service.dart';

/// Optional profile-photo picker used at sign-up and in the Profile
/// tab. Shows the current photo (or an initials/icon fallback) and a
/// camera button to choose/change it. Reports the new base64 photo
/// through [onPhotoSelected]; picking is optional and cancellable.
class ProfilePhotoPicker extends StatefulWidget {
  final String? initialPhotoBase64;
  final String displayName;
  final bool isTeacher;
  final ValueChanged<String> onPhotoSelected;

  const ProfilePhotoPicker({
    super.key,
    this.initialPhotoBase64,
    this.displayName = '',
    this.isTeacher = false,
    required this.onPhotoSelected,
  });

  @override
  State<ProfilePhotoPicker> createState() => _ProfilePhotoPickerState();
}

class _ProfilePhotoPickerState extends State<ProfilePhotoPicker> {
  String? _photoBase64;
  bool _picking = false;

  @override
  void initState() {
    super.initState();
    _photoBase64 = widget.initialPhotoBase64;
  }

  @override
  void didUpdateWidget(ProfilePhotoPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialPhotoBase64 != oldWidget.initialPhotoBase64) {
      _photoBase64 = widget.initialPhotoBase64;
    }
  }

  Future<void> _pick() async {
    setState(() => _picking = true);
    try {
      final photo = await ProfilePhotoService.pickPhotoBase64();
      if (!mounted || photo == null) return;
      setState(() => _photoBase64 = photo);
      widget.onPhotoSelected(photo);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString().replaceFirst('Exception: ', '')),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  String get _initials {
    final parts = widget.displayName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '';
    final first = parts.first[0].toUpperCase();
    final second = parts.length > 1 && parts[1].isNotEmpty
        ? parts[1][0].toUpperCase()
        : '';
    return '$first$second';
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = _photoBase64 != null && _photoBase64!.isNotEmpty;
    return Column(
      children: [
        Stack(
          children: [
            CircleAvatar(
              radius: 44,
              backgroundColor: AppColors.primary.withValues(alpha: 0.1),
              backgroundImage: hasPhoto
                  ? MemoryImage(base64Decode(_photoBase64!))
                  : null,
              child: hasPhoto
                  ? null
                  : _initials.isNotEmpty
                  ? Text(
                      _initials,
                      style: const TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    )
                  : Icon(
                      widget.isTeacher ? Icons.school : Icons.person,
                      size: 44,
                      color: AppColors.primary,
                    ),
            ),
            Positioned(
              right: 0,
              bottom: 0,
              child: Material(
                color: AppColors.primary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: _picking ? null : _pick,
                  child: Padding(
                    padding: const EdgeInsets.all(7),
                    child: _picking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.camera_alt,
                            size: 16,
                            color: Colors.white,
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: _picking ? null : _pick,
          child: Text(hasPhoto ? 'Change Photo' : 'Add Photo (optional)'),
        ),
      ],
    );
  }
}
