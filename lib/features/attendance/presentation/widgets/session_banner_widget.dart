import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';

/// Implicit animations (P5): [AnimatedSwitcher] cross-fades between the
/// "Session Active" and "Session Expired" banners, and [AnimatedOpacity]
/// fades the status dot. No AnimationController is needed because the
/// framework animates between the old and new values automatically.
class SessionBannerWidget extends StatelessWidget {
  final bool isActive;
  final String activeText;
  final String inactiveText;

  const SessionBannerWidget({
    super.key,
    required this.isActive,
    this.activeText = 'Session Active',
    this.inactiveText = 'Session Expired',
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 400),
      transitionBuilder: (child, animation) {
        return FadeTransition(opacity: animation, child: child);
      },
      child: Container(
        key: ValueKey<bool>(isActive),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isActive
              ? AppColors.secondary.withValues(alpha: 0.12)
              : AppColors.error.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedOpacity(
              opacity: isActive ? 1 : 0.35,
              duration: const Duration(milliseconds: 400),
              child: Icon(
                isActive ? Icons.sensors : Icons.timer_off_outlined,
                color: isActive ? AppColors.secondary : AppColors.error,
                size: 20,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              isActive ? activeText : inactiveText,
              style: TextStyle(
                color: isActive ? AppColors.secondary : AppColors.error,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
