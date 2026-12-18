import 'package:class_track/core/utils/attendance_logic.dart';
import 'package:class_track/features/attendance/logic/attendance_cubit.dart';
import 'package:class_track/features/attendance/presentation/screens/student_active_session_screen.dart';
import 'package:class_track/features/attendance/presentation/widgets/countdown_ring_widget.dart';
import 'package:class_track/features/attendance/presentation/widgets/quiz_view.dart';
import 'package:class_track/features/attendance/presentation/widgets/session_banner_widget.dart';
import 'package:class_track/features/classes/data/models/class_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes/fake_attendance_repository.dart';

/// Widget tests (P7). Fake repositories replace Firestore/location, so
/// the screens can be tested without a device or network.
void main() {
  testWidgets('PUNCH IN shows "Outside allowed area" when the fake repository '
      'rejects the attempt', (tester) async {
    final repository = FakeAttendanceRepository()
      ..failureDecision = PunchDecision.outsideArea
      ..fakeDistance = 80;

    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider<AttendanceCubit>(
          create: (_) => AttendanceCubit(repository),
          child: StudentActiveSessionScreen(
            classData: ClassModel(
              id: 'class1',
              name: 'Mobile Programming',
              description: 'Year 4',
              teacherId: 'teacher1',
              teacherName: 'Dr. Teacher',
              joinCode: 'A7K3F9',
            ),
            session: fakeSession(),
            studentId: 'student1',
            studentName: 'Omar',
            studentCode: '12345',
          ),
        ),
      ),
    );

    expect(find.text('PUNCH IN'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('punchInButton')));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(const Key('punchInButton')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.textContaining('Outside allowed area'), findsWidgets);
    expect(repository.punchInCalls, 1);

    // Dispose the countdown/shake animations cleanly.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('quiz cannot be submitted until all 5 questions are answered', (
    tester,
  ) async {
    List<int?>? submittedAnswers;
    // Tall surface so all 5 questions are built and tappable.
    tester.view.physicalSize = const Size(1200, 4200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuizView(
            questions: fakeQuizQuestions(),
            expiryTime: DateTime.now().add(const Duration(minutes: 2)),
            onSubmit: (answers) => submittedAnswers = answers,
          ),
        ),
      ),
    );

    ElevatedButton submitButton() => tester.widget<ElevatedButton>(
      find.byKey(const Key('quizSubmitButton')),
    );

    // Nothing answered yet: submit is disabled.
    expect(submitButton().onPressed, isNull);
    expect(find.textContaining('Answered 0 of 5'), findsOneWidget);

    // Answer every question by tapping the first option of each.
    for (var i = 0; i < 5; i++) {
      final option = find.text('Correct').at(i);
      await tester.ensureVisible(option);
      await tester.tap(option);
      await tester.pump(const Duration(milliseconds: 300));
    }

    expect(find.textContaining('Answered 5 of 5'), findsOneWidget);
    expect(submitButton().onPressed, isNotNull);

    await tester.tap(find.byKey(const Key('quizSubmitButton')));
    await tester.pump();
    expect(submittedAnswers, [0, 0, 0, 0, 0]);

    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('session banner switches between active and expired', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SessionBannerWidget(isActive: true)),
      ),
    );
    expect(find.text('Session Active'), findsOneWidget);

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: SessionBannerWidget(isActive: false)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Session Expired'), findsOneWidget);
  });

  testWidgets('countdown ring shows the remaining time', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CountdownRingWidget(
            expiryTime: DateTime.now().add(const Duration(seconds: 90)),
          ),
        ),
      ),
    );

    // 90 seconds from now; allow one second of test elapsed time.
    expect(
      find.byWidgetPredicate(
        (w) => w is Text && (w.data == '01:30' || w.data == '01:29'),
      ),
      findsOneWidget,
    );
    expect(find.text('Time remaining'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });
}
