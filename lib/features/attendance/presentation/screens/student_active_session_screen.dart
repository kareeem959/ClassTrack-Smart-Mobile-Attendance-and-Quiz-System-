import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/attendance_logic.dart';
import '../../../classes/data/models/class_model.dart';
import '../../data/models/attendance_session_model.dart';
import '../../logic/attendance_cubit.dart';
import '../../logic/attendance_state.dart';
import '../widgets/countdown_ring_widget.dart';
import '../widgets/session_banner_widget.dart';
import 'attendance_quiz_screen.dart';
import 'punch_in_success_screen.dart';

/// Student view of a running session (FR4/FR5).
///
/// Animations (P5):
/// - Implicit: AnimatedContainer punch-in button colour
///   (blue idle, green accepted, red rejected) and the
///   AnimatedSwitcher session banner.
/// - Explicit: AnimationController + Tween countdown ring, plus a
///   short shake of the button when an attempt is rejected.
class StudentActiveSessionScreen extends StatefulWidget {
  final ClassModel classData;
  final AttendanceSessionModel session;
  final String studentId;
  final String studentName;
  final String studentCode;

  const StudentActiveSessionScreen({
    super.key,
    required this.classData,
    required this.session,
    required this.studentId,
    required this.studentName,
    required this.studentCode,
  });

  @override
  State<StudentActiveSessionScreen> createState() =>
      _StudentActiveSessionScreenState();
}

class _StudentActiveSessionScreenState extends State<StudentActiveSessionScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeController;
  late final Animation<double> _shakeAnimation;

  bool _expired = false;

  /// Latest session from the live stream, so a teacher close (or
  /// expiry) is reflected here immediately, not only on tap.
  late AttendanceSessionModel _liveSession;
  String? _statusMessage;
  PunchDecision? _lastDecision;
  double? _distanceMeters;
  bool _checkingDistance = false;

  @override
  void initState() {
    super.initState();
    _liveSession = widget.session;
    _expired = isSessionExpired(DateTime.now(), widget.session.expiryTime);

    // Explicit shake animation: TweenSequence moves the button left and
    // right a few times when an attempt is rejected.
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _shakeAnimation = TweenSequence<double>([
      TweenSequenceItem(tween: Tween(begin: 0, end: -10), weight: 1),
      TweenSequenceItem(tween: Tween(begin: -10, end: 10), weight: 2),
      TweenSequenceItem(tween: Tween(begin: 10, end: -6), weight: 2),
      TweenSequenceItem(tween: Tween(begin: -6, end: 0), weight: 1),
    ]).animate(_shakeController);
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Color get _buttonColor {
    switch (_lastDecision) {
      case PunchDecision.accepted:
        return AppColors.secondary;
      case PunchDecision.outsideArea:
      case PunchDecision.sessionExpired:
      case PunchDecision.alreadyRecorded:
        return AppColors.error;
      case null:
        return AppColors.primary;
    }
  }

  Future<void> _checkDistance() async {
    setState(() => _checkingDistance = true);
    try {
      final distance = await context.read<AttendanceCubit>().currentDistance(
        _liveSession,
      );
      if (!mounted) return;
      setState(() {
        _distanceMeters = distance;
        _statusMessage = isWithinRadius(distance, _liveSession.radius)
            ? 'You are inside the allowed area '
                  '(${distance.toStringAsFixed(1)} m from the teacher).'
            : 'Outside allowed area '
                  '(${distance.toStringAsFixed(1)} m from the teacher, '
                  'allowed ${_liveSession.radius.toInt()} m).';
      });
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _statusMessage = e.toString().replaceFirst('Exception: ', ''),
      );
    } finally {
      if (mounted) setState(() => _checkingDistance = false);
    }
  }

  void _onMainButtonPressed() {
    if (_liveSession.isQuiz) {
      context.read<AttendanceCubit>().verifyQuizLocation(
        session: _liveSession,
        studentId: widget.studentId,
        studentName: widget.studentName,
        studentCode: widget.studentCode,
      );
    } else {
      context.read<AttendanceCubit>().punchIn(
        session: _liveSession,
        studentId: widget.studentId,
        studentName: widget.studentName,
        studentCode: widget.studentCode,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    // Stream the session: if the teacher closes it (or it expires)
    // this screen flips to the expired/closed state upfront, with
    // the punch/quiz actions disabled, instead of erroring on tap.
    return StreamBuilder<AttendanceSessionModel?>(
      stream: context.read<AttendanceCubit>().watchSession(widget.session.id),
      builder: (context, snapshot) {
        if (snapshot.data != null) _liveSession = snapshot.data!;
        return _buildScreen(context);
      },
    );
  }

  Widget _buildScreen(BuildContext context) {
    final session = _liveSession;
    final isQuiz = session.isQuiz;
    final sessionEnded = _expired || !session.isActiveAt(DateTime.now());
    final endedLabel = session.isClosed ? 'Session Closed' : 'Session Expired';
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Active Attendance',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: BlocConsumer<AttendanceCubit, AttendanceState>(
        listener: (context, state) {
          if (state is PunchInSuccess) {
            setState(() {
              _lastDecision = PunchDecision.accepted;
              _distanceMeters = state.record.distance;
              _statusMessage = punchDecisionMessage(
                PunchDecision.accepted,
                state.record.distance,
              );
            });
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    PunchInSuccessScreen(className: widget.classData.name),
              ),
            );
          } else if (state is QuizLocationVerified) {
            setState(() {
              _lastDecision = PunchDecision.accepted;
              _distanceMeters = state.distance;
            });
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (_) => AttendanceQuizScreen(
                  session: _liveSession,
                  studentId: widget.studentId,
                  studentName: widget.studentName,
                  studentCode: widget.studentCode,
                  className: widget.classData.name,
                ),
              ),
            );
          } else if (state is AttendanceError) {
            setState(() {
              _lastDecision = state.decision;
              _statusMessage = state.message;
              if (state.decision == PunchDecision.sessionExpired) {
                _expired = true;
              }
            });
            // Shake the button on rejection (explicit animation, P5).
            _shakeController.forward(from: 0);
          }
        },
        builder: (context, state) {
          final isLoading = state is AttendanceLoading;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.school,
                        color: Colors.white,
                        size: 32,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.classData.name,
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            widget.classData.teacherName,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                          Text(
                            'Student: ${widget.studentName}'
                            '${widget.studentCode.isEmpty ? '' : ' (${widget.studentCode})'}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SessionBannerWidget(
                  isActive: !sessionEnded,
                  inactiveText: endedLabel,
                  activeText: isQuiz
                      ? 'Session Active — Location-Restricted Quiz'
                      : 'Session Active — Location Punch-In',
                ),
                const SizedBox(height: 20),
                CountdownRingWidget(
                  expiryTime: session.expiryTime,
                  totalSeconds: session.durationMinutes * 60,
                  onExpire: () {
                    if (mounted) setState(() => _expired = true);
                  },
                ),
                const SizedBox(height: 20),
                Card(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        _detailRow(
                          Icons.radar,
                          'Allowed Radius',
                          '${session.radius.toInt()} meters',
                        ),
                        const SizedBox(height: 12),
                        _detailRow(
                          Icons.my_location,
                          'Your Distance',
                          _distanceMeters == null
                              ? 'Not checked yet'
                              : '${_distanceMeters!.toStringAsFixed(1)} meters',
                        ),
                        const SizedBox(height: 12),
                        _detailRow(
                          Icons.access_time,
                          'Started At',
                          DateFormat('hh:mm a').format(session.startTime),
                        ),
                        const SizedBox(height: 12),
                        _detailRow(
                          Icons.timer_off_outlined,
                          'Expires At',
                          DateFormat('hh:mm a').format(session.expiryTime),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                if (_statusMessage != null)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _buttonColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      _statusMessage!,
                      key: const Key('punchStatusMessage'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _buttonColor,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _checkingDistance || sessionEnded
                      ? null
                      : _checkDistance,
                  icon: _checkingDistance
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                  label: const Text('Check My Distance'),
                ),
                const SizedBox(height: 16),
                // Implicit animation (P5): AnimatedContainer animates
                // the button colour between idle/accepted/rejected.
                AnimatedBuilder(
                  animation: _shakeAnimation,
                  builder: (context, child) {
                    return Transform.translate(
                      offset: Offset(_shakeAnimation.value, 0),
                      child: child,
                    );
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    width: double.infinity,
                    height: 56,
                    decoration: BoxDecoration(
                      color: sessionEnded ? AppColors.border : _buttonColor,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: const Key('punchInButton'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: (sessionEnded || isLoading)
                            ? null
                            : _onMainButtonPressed,
                        child: Center(
                          child: isLoading
                              ? const CircularProgressIndicator(
                                  color: Colors.white,
                                )
                              : Text(
                                  sessionEnded
                                      ? endedLabel
                                      : isQuiz
                                      ? 'VERIFY LOCATION & START QUIZ'
                                      : 'PUNCH IN',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Make sure you are inside the classroom area and '
                  'location access is enabled.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _detailRow(IconData icon, String title, String value) {
    return Row(
      children: [
        Icon(icon, color: AppColors.textSecondary, size: 20),
        const SizedBox(width: 12),
        Text(title, style: const TextStyle(color: AppColors.textSecondary)),
        const Spacer(),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
  }
}
