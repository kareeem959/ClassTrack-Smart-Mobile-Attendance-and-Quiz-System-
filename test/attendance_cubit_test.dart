import 'package:class_track/core/utils/attendance_logic.dart';
import 'package:class_track/features/attendance/data/models/attendance_session_model.dart';
import 'package:class_track/features/attendance/logic/attendance_cubit.dart';
import 'package:class_track/features/attendance/logic/attendance_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_attendance_repository.dart';

/// ViewModel tests with a hand-written fake repository (P7).
/// Constructor injection is what makes this possible (FR9).
void main() {
  group('AttendanceCubit with FakeAttendanceRepository', () {
    test('punchIn emits loading then success', () async {
      final repository = FakeAttendanceRepository();
      final cubit = AttendanceCubit(repository);
      final states = <AttendanceState>[];
      final subscription = cubit.stream.listen(states.add);

      await cubit.punchIn(
        session: fakeSession(),
        studentId: 'student1',
        studentName: 'Omar',
        studentCode: '12345',
      );
      await Future<void>.delayed(Duration.zero);

      expect(states.first, isA<AttendanceLoading>());
      expect(states.last, isA<PunchInSuccess>());
      expect(repository.punchInCalls, 1);

      await subscription.cancel();
      await cubit.close();
    });

    test('punchIn outside the area emits a clear error decision', () async {
      final repository = FakeAttendanceRepository()
        ..failureDecision = PunchDecision.outsideArea
        ..fakeDistance = 80;
      final cubit = AttendanceCubit(repository);

      await cubit.punchIn(
        session: fakeSession(),
        studentId: 'student1',
        studentName: 'Omar',
        studentCode: '12345',
      );

      final state = cubit.state;
      expect(state, isA<AttendanceError>());
      final error = state as AttendanceError;
      expect(error.decision, PunchDecision.outsideArea);
      expect(error.message, contains('Outside allowed area'));

      await cubit.close();
    });

    test('submitQuizAnswers saves the calculated score', () async {
      final repository = FakeAttendanceRepository();
      final cubit = AttendanceCubit(repository);
      final session = fakeSession(
        mode: AttendanceMode.quiz,
        quizQuestions: fakeQuizQuestions(),
      );

      await cubit.submitQuizAnswers(
        session: session,
        studentId: 'student1',
        studentName: 'Omar',
        studentCode: '12345',
        answers: const [0, 0, 0, 1, 1],
      );

      final state = cubit.state;
      expect(state, isA<QuizSubmittedSuccess>());
      expect((state as QuizSubmittedSuccess).record.quizScore, 3);
      expect(repository.submitQuizCalls, 1);

      await cubit.close();
    });
  });
}
