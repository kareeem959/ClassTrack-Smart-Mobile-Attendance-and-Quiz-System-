import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/utils/attendance_logic.dart';
import '../../../attendance/data/models/attendance_session_model.dart';
import '../../../attendance/logic/attendance_cubit.dart';
import '../../../attendance/presentation/screens/student_active_session_screen.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../../auth/logic/auth_state.dart';
import '../../../auth/presentation/screens/role_selection_screen.dart';
import '../../../auth/presentation/widgets/profile_view.dart';
import '../../data/models/class_model.dart';
import '../../logic/classes_cubit.dart';
import 'qr_scan_screen.dart';

/// Student home with four working tabs: Home, Classes, Attendance,
/// Profile (previously there was no bottom navigation at all).
class StudentHomeScreen extends StatefulWidget {
  const StudentHomeScreen({super.key});

  @override
  State<StudentHomeScreen> createState() => _StudentHomeScreenState();
}

class _StudentHomeScreenState extends State<StudentHomeScreen> {
  int _currentIndex = 0;

  /// Rebuilds periodically so a green indicator flips to red at
  /// expiry and the red one disappears after five minutes, even
  /// without any new Firestore event.
  Timer? _indicatorTimer;
  UserModel? _user;
  List<ClassModel> _classes = const [];

  String get studentId => _user?.uid ?? '';
  String get studentName => _user?.name ?? '';
  String get studentCode => _user?.studentCode ?? '';

  @override
  void initState() {
    super.initState();
    _loadStudentClasses();
    _indicatorTimer = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _indicatorTimer?.cancel();
    super.dispose();
  }

  void _loadStudentClasses() {
    final authState = context.read<AuthCubit>().state;
    if (authState is Authenticated) {
      _user = authState.user;
      context.read<ClassesCubit>().getStudentClasses(studentId);
    }
  }

  Future<void> _checkForActiveSession(ClassModel classModel) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    try {
      final session = await context.read<AttendanceCubit>().findActiveSession(
        classModel.id,
      );
      if (!mounted) return;
      Navigator.pop(context);
      if (session != null) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StudentActiveSessionScreen(
              classData: classModel,
              session: session,
              studentId: studentId,
              studentName: studentName,
              studentCode: studentCode,
            ),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No active session for this class right now.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<AuthCubit, AuthState>(
      listener: (context, state) {
        if (state is Unauthenticated) {
          Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => const RoleSelectionScreen()),
            (route) => false,
          );
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            _titles[_currentIndex],
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.bold,
              fontSize: 24,
            ),
          ),
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            IconButton(
              tooltip: 'Log out',
              icon: const Icon(Icons.logout, color: AppColors.error),
              onPressed: () => context.read<AuthCubit>().logout(),
            ),
          ],
        ),
        body: BlocConsumer<ClassesCubit, ClassesState>(
          listener: (context, state) {
            if (state is ClassJoinedSuccess) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Successfully joined the class!'),
                  backgroundColor: AppColors.secondary,
                ),
              );
              _loadStudentClasses();
            } else if (state is ClassesError) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(state.message),
                  backgroundColor: AppColors.error,
                ),
              );
            }
            if (state is ClassesLoaded) _classes = state.classes;
          },
          builder: (context, state) {
            final classes = state is ClassesLoaded ? state.classes : _classes;
            switch (_currentIndex) {
              case 1:
                return _classesPage(state, classes);
              case 2:
                return _attendancePage();
              case 3:
                return _user == null
                    ? const Center(child: CircularProgressIndicator())
                    : ProfileView(user: _user!);
              default:
                return _homePage(state, classes);
            }
          },
        ),
        floatingActionButton: _currentIndex == 0 || _currentIndex == 1
            ? FloatingActionButton.extended(
                onPressed: () => _showJoinClassDialog(context),
                backgroundColor: AppColors.primary,
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text(
                  'Join Class',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
            : null,
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          selectedItemColor: AppColors.primary,
          unselectedItemColor: const Color(0xFF95A5A6),
          showUnselectedLabels: true,
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.home_filled),
              label: 'Home',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.class_outlined),
              label: 'Classes',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.check_circle_outline),
              label: 'Attendance',
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.person_outline),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  static const _titles = ['Home', 'My Classes', 'Attendance', 'Profile'];

  Widget _homePage(ClassesState state, List<ClassModel> classes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Hello, ${studentName.isEmpty ? 'Student' : studentName}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                classes.isEmpty
                    ? 'Join a class with its code or QR to get started.'
                    : 'You are enrolled in ${classes.length} '
                          '${classes.length == 1 ? 'class' : 'classes'}. '
                          'Tap a class to check for an active session.',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
            ],
          ),
        ),
        Expanded(child: _classesList(state, classes)),
      ],
    );
  }

  Widget _classesPage(ClassesState state, List<ClassModel> classes) {
    return _classesList(state, classes);
  }

  Widget _classesList(ClassesState state, List<ClassModel> classes) {
    if (state is ClassesLoading && classes.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (classes.isEmpty) return _buildEmptyView();
    return StreamBuilder<Map<String, AttendanceSessionModel>>(
      stream: context.read<AttendanceCubit>().watchLatestSessionsForClasses(
        classes.map((c) => c.id).toList(),
      ),
      builder: (context, snapshot) {
        final latestSessions =
            snapshot.data ?? const <String, AttendanceSessionModel>{};
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
          itemCount: classes.length,
          itemBuilder: (context, index) {
            final classModel = classes[index];
            final indicatorBadge = _sessionIndicatorBadge(
              classModel,
              latestSessions,
            );
            final latestSession = latestSessions[classModel.id];
            final indicator = latestSession == null
                ? SessionIndicator.none
                : sessionIndicator(
                    now: DateTime.now(),
                    startTime: latestSession.startTime,
                    expiryTime: latestSession.expiryTime,
                    status: latestSession.status,
                    closedAt: latestSession.closedAt,
                  );
            return Card(
              elevation: 2,
              margin: const EdgeInsets.only(bottom: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              clipBehavior: Clip.antiAlias,
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: ListTile(
                        onTap: () => _checkForActiveSession(classModel),
                        contentPadding: const EdgeInsets.all(16),
                        title: Text(
                          classModel.name,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (classModel.description.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(classModel.description),
                            ],
                            const SizedBox(height: 8),
                            Text(
                              'Teacher: ${classModel.teacherName}',
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            if (indicatorBadge != null) ...[
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: indicatorBadge,
                              ),
                            ],
                          ],
                        ),
                        trailing: const Icon(Icons.chevron_right),
                      ),
                    ),
                    if (indicator != SessionIndicator.none)
                      Container(
                        width: 8,
                        color: indicator == SessionIndicator.active
                            ? AppColors.secondary
                            : AppColors.error,
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// Green "Active session" / red "Session expired" badge shown on
  /// the class card, or null when there is nothing to show.
  Widget? _sessionIndicatorBadge(
    ClassModel classModel,
    Map<String, AttendanceSessionModel> latestSessions,
  ) {
    final session = latestSessions[classModel.id];
    if (session == null) return null;
    final indicator = sessionIndicator(
      now: DateTime.now(),
      startTime: session.startTime,
      expiryTime: session.expiryTime,
      status: session.status,
      closedAt: session.closedAt,
    );
    if (indicator == SessionIndicator.none) return null;
    final isActive = indicator == SessionIndicator.active;
    final color = isActive ? AppColors.secondary : AppColors.error;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isActive ? Icons.sensors : Icons.timer_off_outlined,
            size: 14,
            color: color,
          ),
          const SizedBox(width: 6),
          Text(
            isActive ? 'Active session' : 'Session expired',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _attendancePage() {
    return StreamBuilder(
      stream: context.read<AttendanceCubit>().watchStudentRecords(studentId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Error: ${snapshot.error}'));
        }
        final records = snapshot.data ?? const [];
        if (records.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text(
                'No attendance records yet.\n'
                'Your punch-ins and quiz results will appear here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 16),
              ),
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: records.length,
          itemBuilder: (context, index) {
            final record = records[index];
            final className = _classes
                .firstWhere(
                  (c) => c.id == record.classId,
                  orElse: () => ClassModel(
                    id: record.classId,
                    name: 'Class',
                    description: '',
                    teacherId: record.teacherId,
                    teacherName: '',
                    joinCode: '',
                  ),
                )
                .name;
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: ListTile(
                leading: Icon(
                  record.isPresent ? Icons.check_circle : Icons.cancel_outlined,
                  color: record.isPresent
                      ? AppColors.secondary
                      : AppColors.error,
                ),
                title: Text(
                  className,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${_formatDateTime(record.timestamp)} • '
                  '${record.isPresent ? 'Present' : 'Rejected'}'
                  '${record.quizScore != null ? ' • Quiz ${record.quizScore}/5' : ''}',
                ),
              ),
            );
          },
        );
      },
    );
  }

  String _formatDateTime(DateTime time) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(time.day)}/${two(time.month)}/${time.year} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.class_outlined,
            size: 80,
            color: AppColors.textSecondary.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          const Text(
            "You haven't joined any classes yet.",
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 16,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Tap Join Class below to join one.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 14),
          ),
        ],
      ),
    );
  }

  void _showJoinClassDialog(BuildContext context) {
    final codeController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Join a Class',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: codeController,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: 'Enter Class Code',
                  prefixIcon: const Icon(Icons.pin_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  // AI feature (P6): scan the teacher QR with ML Kit.
                  // The scan screen shows the detected code and the
                  // student confirms there; joining then happens
                  // immediately instead of leaving the code sitting in
                  // this dialog with no action.
                  final scannedCode = await Navigator.push<String>(
                    dialogContext,
                    MaterialPageRoute(builder: (_) => const QrScanScreen()),
                  );
                  if (scannedCode != null && scannedCode.isNotEmpty) {
                    if (!dialogContext.mounted) return;
                    Navigator.pop(dialogContext);
                    if (!mounted) return;
                    context.read<ClassesCubit>().joinClass(
                      scannedCode,
                      studentId,
                    );
                  }
                },
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scan QR Code'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              if (codeController.text.trim().isNotEmpty) {
                context.read<ClassesCubit>().joinClass(
                  codeController.text.trim(),
                  studentId,
                );
                Navigator.pop(dialogContext);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('Join', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}
