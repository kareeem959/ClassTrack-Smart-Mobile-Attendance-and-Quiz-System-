import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/attendance_logic.dart';
import '../../../../core/utils/formatters.dart';

/// Explicit animation (P5): a circular countdown ring driven by an
/// [AnimationController] with a [Tween], using vsync and disposed
/// correctly. The ring shrinks from the remaining fraction of the
/// session (teacher-chosen length) down to zero.
class CountdownRingWidget extends StatefulWidget {
  final DateTime expiryTime;
  final VoidCallback? onExpire;

  /// Total session length the ring fraction is measured against.
  final int totalSeconds;

  const CountdownRingWidget({
    super.key,
    required this.expiryTime,
    this.onExpire,
    this.totalSeconds = 120,
  });

  @override
  State<CountdownRingWidget> createState() => _CountdownRingWidgetState();
}

class _CountdownRingWidgetState extends State<CountdownRingWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _ringAnimation;
  bool _expireNotified = false;

  @override
  void initState() {
    super.initState();
    final remaining = remainingSeconds(DateTime.now(), widget.expiryTime);
    _controller = AnimationController(
      vsync: this,
      duration: Duration(seconds: remaining == 0 ? 1 : remaining),
    );
    // Tween from the remaining fraction of the session down to empty.
    _ringAnimation = Tween<double>(
      begin: widget.totalSeconds == 0
          ? 0
          : (remaining / widget.totalSeconds).clamp(0.0, 1.0),
      end: 0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.linear));

    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && !_expireNotified) {
        _expireNotified = true;
        widget.onExpire?.call();
      }
    });

    if (remaining > 0) {
      _controller.forward();
    } else {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ringAnimation,
      builder: (context, child) {
        final seconds = remainingSeconds(DateTime.now(), widget.expiryTime);
        final expired = seconds <= 0;
        return SizedBox(
          width: 140,
          height: 140,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox(
                width: 140,
                height: 140,
                child: CircularProgressIndicator(
                  value: _ringAnimation.value,
                  strokeWidth: 10,
                  backgroundColor: AppColors.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    expired ? AppColors.error : AppColors.secondary,
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.formatTimer(seconds),
                    style: TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                      color: expired ? AppColors.error : AppColors.textPrimary,
                    ),
                  ),
                  Text(
                    expired ? 'Session Expired' : 'Time remaining',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}
