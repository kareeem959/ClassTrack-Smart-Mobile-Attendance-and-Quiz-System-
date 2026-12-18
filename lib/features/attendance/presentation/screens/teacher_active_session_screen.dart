import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../classes/data/models/class_model.dart';
import '../../data/models/attendance_record_model.dart';
import '../../data/models/attendance_session_model.dart';
import '../../logic/attendance_cubit.dart';
import '../widgets/countdown_ring_widget.dart';
import '../widgets/session_banner_widget.dart';
import 'record_details_screen.dart';

/// Teacher dashboard (FR8): the attendance list updates in real time
/// from a Firestore stream, and Mode 2 quiz scores stay visible after
/// the session closes. Streams come from the ViewModel/repository,
/// never directly from Firestore in the widget (FR9).
class TeacherActiveSessionScreen extends StatelessWidget {
  final String sessionId;
  final ClassModel classData;
  final double radius;

  const TeacherActiveSessionScreen({
    super.key,
    required this.sessionId,
    required this.classData,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<AttendanceCubit>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text(
          'Active Session',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.textPrimary),
      ),
      body: StreamBuilder<AttendanceSessionModel?>(
        stream: cubit.watchSession(sessionId),
        builder: (context, sessionSnapshot) {
          final session = sessionSnapshot.data;
          final isActive = session?.isActiveAt(DateTime.now()) ?? false;
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                SessionBannerWidget(
                  isActive: isActive,
                  activeText: session?.isQuiz == true
                      ? 'Session Active — Quiz Mode'
                      : 'Session Active — Punch-In Mode',
                ),
                const SizedBox(height: 16),
                if (session != null)
                  CountdownRingWidget(
                    expiryTime: session.expiryTime,
                    totalSeconds: session.durationMinutes * 60,
                  ),
                const SizedBox(height: 12),
                Text(
                  '${classData.name} • Radius: ${radius.toInt()} meters'
                  '${session == null ? '' : ' • ${session.durationMinutes} min'}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (isActive)
                  TextButton.icon(
                    onPressed: () async {
                      await cubit.closeSession(sessionId);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Session closed. Results stay visible below.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('Close Session Now'),
                  ),
                const SizedBox(height: 8),
                Expanded(
                  child: StreamBuilder<List<AttendanceRecordModel>>(
                    stream: cubit.watchRecords(
                      sessionId,
                      teacherId: session?.teacherId ?? classData.teacherId,
                    ),
                    builder: (context, recordsSnapshot) {
                      if (recordsSnapshot.connectionState ==
                          ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      if (recordsSnapshot.hasError) {
                        return Center(
                          child: Text(
                            'Could not load attendance: '
                            '${recordsSnapshot.error}',
                            textAlign: TextAlign.center,
                          ),
                        );
                      }
                      final records = recordsSnapshot.data ?? const [];
                      final presentCount = records
                          .where((r) => r.isPresent)
                          .length;
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Attendance — $presentCount present / '
                            '${records.length} attempts',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Expanded(
                            child: records.isEmpty
                                ? const Center(
                                    child: Text(
                                      'No students joined yet.',
                                      style: TextStyle(
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    itemCount: records.length,
                                    itemBuilder: (context, index) {
                                      return _recordTile(
                                        context,
                                        records[index],
                                        session,
                                      );
                                    },
                                  ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _recordTile(
    BuildContext context,
    AttendanceRecordModel record,
    AttendanceSessionModel? session,
  ) {
    final color = record.isPresent ? AppColors.secondary : AppColors.error;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        // The whole row (including the Present/Rejected chip) opens
        // the details: quiz answers in Mode 2, punch-in info in Mode 1.
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                RecordDetailsScreen(record: record, session: session),
          ),
        ),
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.12),
          child: Icon(
            record.isPresent ? Icons.check : Icons.close,
            color: color,
          ),
        ),
        title: Text(
          record.studentName.isEmpty ? 'Unknown' : record.studentName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${record.studentCode} • '
          '${record.distance.toStringAsFixed(1)} m away'
          '${record.quizScore == null ? '' : ' • Quiz score: ${record.quizScore}/5'}',
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                record.isPresent ? 'Present' : 'Rejected',
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right, color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
