import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../attendance/logic/attendance_cubit.dart';
import '../../../attendance/presentation/screens/start_attendance_screen.dart';
import '../../../attendance/presentation/screens/teacher_active_session_screen.dart';
import '../../../auth/data/models/user_model.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../../auth/logic/auth_state.dart';
import '../../../auth/presentation/screens/role_selection_screen.dart';
import '../../../auth/presentation/widgets/profile_view.dart';
import '../../data/models/class_model.dart';
import '../../logic/classes_cubit.dart';
import 'join_qr_screen.dart';

/// Teacher home with four working tabs: Home, Classes, Attendance,
/// Profile. Tapping a tab switches the page (previously the bar only
/// highlighted and the body never changed).
class TeacherHomeScreen extends StatefulWidget {
  const TeacherHomeScreen({super.key});

  @override
  State<TeacherHomeScreen> createState() => _TeacherHomeScreenState();
}

class _TeacherHomeScreenState extends State<TeacherHomeScreen> {
  int _currentIndex = 0;
  UserModel? _user;
  List<ClassModel> _classes = const [];

  static const _cardColors = [
    Color(0xFF2ECC71),
    Color(0xFF1E73E8),
    Color(0xFFE74C3C),
    Color(0xFFF39C12),
  ];

  @override
  void initState() {
    super.initState();
    _loadTeacherClasses();
  }

  void _loadTeacherClasses() {
    final authState = context.read<AuthCubit>().state;
    if (authState is Authenticated) {
      _user = authState.user;
      context.read<ClassesCubit>().getTeacherClasses(_user!.uid);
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
        backgroundColor: const Color(0xFFF8F9FA),
        body: SafeArea(child: _buildPage()),
        floatingActionButton: _currentIndex == 0 || _currentIndex == 1
            ? FloatingActionButton.extended(
                onPressed: () => _showCreateClassDialog(context),
                backgroundColor: const Color(0xFF1E73E8),
                elevation: 4,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text(
                  'Create New Class',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              )
            : null,
        floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) => setState(() => _currentIndex = index),
          selectedItemColor: const Color(0xFF1E73E8),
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

  Widget _buildPage() {
    switch (_currentIndex) {
      case 1:
        return _classesPage(title: 'My Classes');
      case 2:
        return _attendancePage();
      case 3:
        return _user == null
            ? const Center(child: CircularProgressIndicator())
            : ProfileView(user: _user!);
      default:
        return _homePage();
    }
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: const Color(0xFF1E73E8).withValues(alpha: 0.1),
            child: const Icon(Icons.school, color: Color(0xFF1E73E8)),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _user?.name ?? 'Teacher',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF2C3E50),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                const Text(
                  'Teacher',
                  style: TextStyle(fontSize: 14, color: Color(0xFF7F8C8D)),
                ),
              ],
            ),
          ),
          // Clear log-out action (this used to be a bell icon).
          IconButton(
            tooltip: 'Log out',
            icon: const Icon(Icons.logout, color: AppColors.error, size: 26),
            onPressed: () => context.read<AuthCubit>().logout(),
          ),
        ],
      ),
    );
  }

  Widget _homePage() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _header(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'My Classes',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2C3E50),
                ),
              ),
              TextButton(
                onPressed: () => setState(() => _currentIndex = 1),
                child: const Text(
                  'See All',
                  style: TextStyle(
                    color: Color(0xFF1E73E8),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Expanded(child: _classesList()),
      ],
    );
  }

  Widget _classesPage({required String title}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C3E50),
            ),
          ),
        ),
        Expanded(child: _classesList()),
      ],
    );
  }

  Widget _classesList() {
    return BlocConsumer<ClassesCubit, ClassesState>(
      listener: (context, state) {
        if (state is ClassCreatedSuccess) _loadTeacherClasses();
        if (state is ClassesLoaded) _classes = state.classes;
      },
      builder: (context, state) {
        if (state is ClassesLoading && _classes.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }
        final classes = state is ClassesLoaded ? state.classes : _classes;
        if (classes.isEmpty) return _buildEmptyView();
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 96),
          itemCount: classes.length,
          itemBuilder: (context, index) => _classCard(classes[index], index),
        );
      },
    );
  }

  Widget _classCard(ClassModel classModel, int index) {
    final iconColor = _cardColors[index % _cardColors.length];
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          // Tapping the class info starts attendance. The QR button is
          // a separate target outside this InkWell, so the two taps can
          // never compete (the old nested GestureDetector + IconButton
          // swallowed QR taps on some phones).
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => StartAttendanceScreen(classData: classModel),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: iconColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(Icons.school, color: iconColor, size: 28),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            classModel.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: Color(0xFF2C3E50),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Code: ${classModel.joinCode}',
                            style: const TextStyle(
                              color: Color(0xFF7F8C8D),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Show join QR code',
            iconSize: 30,
            padding: const EdgeInsets.all(14),
            icon: const Icon(Icons.qr_code_2, color: Color(0xFF1E73E8)),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => JoinQrScreen(classData: classModel),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _attendancePage() {
    final teacherId = _user?.uid ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(24, 24, 24, 8),
          child: Text(
            'Attendance Sessions',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF2C3E50),
            ),
          ),
        ),
        Expanded(
          child: StreamBuilder(
            stream: context.read<AttendanceCubit>().watchTeacherSessions(
              teacherId,
            ),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(child: Text('Error: ${snapshot.error}'));
              }
              final sessions = snapshot.data ?? const [];
              if (sessions.isEmpty) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'No attendance sessions yet.\n'
                      'Open a class to start one.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF7F8C8D), fontSize: 16),
                    ),
                  ),
                );
              }
              return ListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                itemCount: sessions.length,
                itemBuilder: (context, index) {
                  final session = sessions[index];
                  final classData = _classes.firstWhere(
                    (c) => c.id == session.classId,
                    orElse: () => ClassModel(
                      id: session.classId,
                      name: 'Class',
                      description: '',
                      teacherId: session.teacherId,
                      teacherName: _user?.name ?? '',
                      joinCode: '',
                    ),
                  );
                  final active = session.isActiveAt(DateTime.now());
                  return Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: ListTile(
                      leading: Icon(
                        session.isQuiz
                            ? Icons.quiz_outlined
                            : Icons.fingerprint,
                        color: active ? AppColors.secondary : AppColors.primary,
                      ),
                      title: Text(
                        '${classData.name} — '
                        '${session.isQuiz ? 'Quiz' : 'Punch-In'}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(
                        '${_formatDateTime(session.startTime)} • '
                        '${active ? 'Active now' : session.status}',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TeacherActiveSessionScreen(
                            sessionId: session.id,
                            classData: classData,
                            radius: session.radius,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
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
            Icons.folder_open,
            size: 80,
            color: const Color(0xFFBDC3C7).withValues(alpha: 0.5),
          ),
          const SizedBox(height: 16),
          const Text(
            'No classes yet.',
            style: TextStyle(
              color: Color(0xFF7F8C8D),
              fontSize: 18,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateClassDialog(BuildContext context) {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final descController = TextEditingController();

    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text(
          'Create New Class',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Class Name',
                    hintText: 'e.g. Mobile Programming',
                    prefixIcon: Icon(Icons.class_outlined),
                    border: OutlineInputBorder(),
                  ),
                  validator: (val) =>
                      (val == null || val.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: descController,
                  decoration: const InputDecoration(
                    labelText: 'Description (Optional)',
                    hintText: 'e.g. Level 2 - Section A',
                    prefixIcon: Icon(Icons.description_outlined),
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              if (formKey.currentState!.validate() && _user != null) {
                context.read<ClassesCubit>().createNewClass(
                  name: nameController.text.trim(),
                  description: descController.text.trim(),
                  teacherId: _user!.uid,
                  teacherName: _user!.name,
                );
                Navigator.pop(dialogContext);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF1E73E8),
            ),
            child: const Text(
              'Create Class',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
