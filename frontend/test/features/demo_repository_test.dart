import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/entities/registration_entity.dart';
import 'package:saamep_frontend/features/auth/domain/failures/auth_failures.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';
import 'package:saamep_frontend/features/demo/data/demo_persistence.dart';
import 'package:saamep_frontend/features/demo/domain/demo_entities.dart';
import 'package:saamep_frontend/features/admin/data/repositories/demo_admin_repository.dart';
import 'package:saamep_frontend/features/admin/domain/admin_entities.dart';

void main() {
  late InMemoryDemoRepository repository;
  late Directory snapshotDirectory;

  setUp(() async {
    snapshotDirectory =
        await Directory.systemTemp.createTemp('saamep-demo-test-');
    await initializeDemoPersistence(directoryPath: snapshotDirectory.path);
    repository = InMemoryDemoRepository();
  });

  tearDown(() async {
    await snapshotDirectory.delete(recursive: true);
  });

  test('seed demo credentials authenticate only the selected actor role',
      () async {
    final student = await repository.login(
      username: 'seble',
      password: 'password123',
      role: UserRole.student,
    );
    expect(student.fullName, 'Seble Mekonnen');

    await expectLater(
      repository.login(
        username: 'seble',
        password: 'password123',
        role: UserRole.teacher,
      ),
      throwsA(isA<RoleMismatchFailure>()),
    );
  });

  test('demo snapshots persist only bcrypt password and recovery hashes',
      () async {
    final account = repository.accounts.firstWhere(
      (item) => item.user.username == 'seble',
    );
    expect(account.passwordHash, matches(RegExp(r'^\$2[aby]\$12\$')));
    await repository.login(
      username: 'seble',
      password: 'password123',
      role: UserRole.student,
    );
    repository.updateStudentSecurityQuestion(
      username: 'seble',
      securityQuestion: 'First school?',
      securityAnswer: 'My private answer',
    );

    final snapshot = readDemoSnapshot('saamep_local_demo_state_v1')!;
    expect(snapshot, contains('"passwordHash":"'));
    expect(snapshot, contains('"recoveryAnswerHashes"'));
    expect(snapshot, isNot(contains('"password":')));
    expect(snapshot, isNot(contains('"recoveryAnswers"')));
    expect(snapshot, isNot(contains('My private answer')));
    expect(snapshot, isNot(contains('"password123"')));
  });

  test('legacy snapshots default missing boolean fields safely', () {
    repository.approvalRequired = true;
    final snapshot = jsonDecode(
      readDemoSnapshot('saamep_local_demo_state_v1')!,
    ) as Map<String, dynamic>;
    for (final quiz in snapshot['quizzes'] as List<dynamic>) {
      (quiz as Map<String, dynamic>).remove('isComprehensive');
    }
    for (final account in snapshot['accounts'] as List<dynamic>) {
      (account as Map<String, dynamic>).remove('mustChangePassword');
    }
    writeDemoSnapshot(
      'saamep_local_demo_state_v1',
      jsonEncode(snapshot),
    );

    final restored = InMemoryDemoRepository.restore();

    expect(
        restored.accounts.any((item) => item.user.username == 'seble'), isTrue);
    expect(restored.quizzes, isNotEmpty);
    expect(restored.quizzes.every((quiz) => !quiz.isComprehensive), isTrue);
    expect(
      restored.accounts.every((item) => !item.user.mustChangePassword),
      isTrue,
    );
  });

  test('corrupted snapshots are discarded and seeded defaults are restored',
      () {
    writeDemoSnapshot(
      'saamep_local_demo_state_v1',
      '{"version":2,"quizzes":[',
    );

    final restored = InMemoryDemoRepository.restore();

    expect(
        restored.accounts.any((item) => item.user.username == 'seble'), isTrue);
    expect(restored.subjects, contains('Mathematics'));
    expect(restored.quizzes, isNotEmpty);
    expect(readDemoSnapshot('saamep_local_demo_state_v1'), isNull);
  });

  test('demo catalog exposes only the six adapted subjects', () {
    expect(repository.subjects, [
      'Mathematics',
      'English',
      'General Science',
      'ሕብረተሰብ',
      'Citizenship',
      'አማርኛ',
    ]);
  });

  test('Demo seeds Grade 8 timed quizzes and past exams only', () {
    expect(repository.quizzes.every((quiz) => quiz.grade == 'Grade 8'), isTrue);
    expect(
        repository.pastExams.every((exam) => exam.grade == 'Grade 8'), isTrue);
    for (final subject in repository.subjects) {
      final quizzes = repository.quizzes
          .where((quiz) =>
              quiz.grade == 'Grade 8' &&
              quiz.subject == subject &&
              quiz.isPublished)
          .toList();
      final exams = repository.pastExams
          .where((exam) =>
              exam.grade == 'Grade 8' &&
              exam.subject == subject &&
              exam.isPublished)
          .toList();
      expect(quizzes, hasLength(2), reason: 'Grade 8 $subject quizzes');
      expect(exams, hasLength(5), reason: 'Grade 8 $subject exams');
      expect(
        exams.map((exam) => exam.examYear).toSet(),
        {
          '2015 E.C.',
          '2016 E.C.',
          '2017 E.C.',
          '2018 E.C.',
          '2019 E.C.',
        },
      );
      for (final assessment in [...quizzes, ...exams]) {
        expect(
          repository.questions
              .where((question) => question.quizId == assessment.id),
          hasLength(4),
          reason: '${assessment.title} questions',
        );
      }
    }
  });

  test('demo curriculum seeds bilingual titles, chapters, and questions', () {
    final seededQuizzes = repository.quizzes
        .where((quiz) => quiz.id.startsWith('mau-assessment-'))
        .toList();
    expect(seededQuizzes, isNotEmpty);
    expect(
      seededQuizzes.every(
        (quiz) =>
            quiz.titleAm?.isNotEmpty == true &&
            quiz.chapterAm?.isNotEmpty == true,
      ),
      isTrue,
    );

    final seededQuestions = repository.questions
        .where((question) =>
            question.quizId?.startsWith('mau-assessment-') == true)
        .toList();
    expect(seededQuestions, isNotEmpty);
    expect(
      seededQuestions.every(
        (question) =>
            question.promptAm?.isNotEmpty == true &&
            question.optionsAm?.length == question.options.length &&
            question.explanationAm?.isNotEmpty == true,
      ),
      isTrue,
      reason: seededQuestions
          .where(
            (question) =>
                question.promptAm?.isNotEmpty != true ||
                question.optionsAm?.length != question.options.length ||
                question.explanationAm?.isNotEmpty != true,
          )
          .map((question) => question.prompt)
          .join(', '),
    );

    final seededMaterials = repository.materials
        .where((material) =>
            material.id.startsWith('mau-book-') ||
            material.id.startsWith('mau-video-'))
        .toList();
    expect(seededMaterials, isNotEmpty);
    expect(
      seededMaterials.every(
        (material) =>
            material.titleAm?.isNotEmpty == true &&
            material.chapterAm?.isNotEmpty == true,
      ),
      isTrue,
    );
  });

  test('Demo Past Exams accept only Grade 8 supported E.C. years', () {
    final validExam = DemoQuiz(
      id: '',
      subject: 'Mathematics',
      grade: 'Grade 8',
      title: 'Teacher practice paper',
      chapter: 'Comprehensive review',
      durationMinutes: 60,
      isPublished: false,
      createdAt: DateTime.utc(2025),
      createdBy: 'teacher_abay',
      examType: 'PAST_EXAM',
      examYear: '2019 E.C.',
    );
    expect(() => repository.addQuiz(validExam), returnsNormally);

    expect(
      () => repository.addQuiz(DemoQuiz(
        id: '',
        subject: 'Mathematics',
        grade: 'Grade 8',
        title: 'Unsupported year',
        chapter: 'Comprehensive review',
        durationMinutes: 60,
        isPublished: false,
        createdAt: DateTime.utc(2025),
        createdBy: 'teacher_abay',
        examType: 'PAST_EXAM',
        examYear: 'School Midterm',
      )),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => repository.addQuiz(DemoQuiz(
        id: '',
        subject: 'Mathematics',
        grade: 'Grade 9',
        title: 'Wrong grade',
        chapter: 'Comprehensive review',
        durationMinutes: 60,
        isPublished: false,
        createdAt: DateTime.utc(2025),
        createdBy: 'teacher_abay',
        examType: 'PAST_EXAM',
        examYear: '2019 E.C.',
      )),
      throwsA(isA<FormatException>()),
    );
  });

  test('student name, recovery question, and password persist in Demo Mode',
      () async {
    await repository.login(
      username: 'seble',
      password: 'password123',
      role: UserRole.student,
    );
    repository.updateAccountProfile(
      username: 'seble',
      fullName: 'Seble Demo Updated',
    );
    repository.updateStudentSecurityQuestion(
      username: 'seble',
      securityQuestion: 'What city were you born in?',
      securityAnswer: 'Mekele',
    );
    repository.changeStudentPassword(
      username: 'seble',
      currentPassword: 'password123',
      newPassword: 'A-new-demo-password-123',
    );

    final restored = InMemoryDemoRepository.restore();
    final student = await restored.login(
      username: 'seble',
      password: 'A-new-demo-password-123',
      role: UserRole.student,
    );
    expect(student.fullName, 'Seble Demo Updated');
    expect(
      restored.recoveryQuestion('seble').question,
      'What city were you born in?',
    );
  });

  test('teacher profile, security question and password changes persist',
      () async {
    repository.updateTeacherProfile(
      username: 'teacher_abay',
      fullName: 'Abay Updated',
      specialization: 'English',
    );
    repository.updateTeacherSecurityQuestion(
      username: 'teacher_abay',
      securityQuestion: 'What city were you born in?',
      securityAnswer: 'Mekele',
    );
    repository.changeTeacherPassword(
      username: 'teacher_abay',
      currentPassword: 'password123',
      newPassword: 'A-new-demo-password-123',
    );

    final restored = InMemoryDemoRepository.restore();
    final teacher = await restored.login(
      username: 'teacher_abay',
      password: 'A-new-demo-password-123',
      role: UserRole.teacher,
    );
    expect(teacher.fullName, 'Abay Updated');
    expect(teacher.specialization, 'English');
    expect(teacher.role, UserRole.teacher);
    expect(teacher.status, AccountStatus.active);
    expect(
      restored.recoveryQuestion('teacher_abay').question,
      'What city were you born in?',
    );
    await expectLater(
      restored.login(
        username: 'teacher_abay',
        password: 'password123',
        role: UserRole.teacher,
      ),
      throwsA(isA<InvalidCredentialsFailure>()),
    );
    await expectLater(
      restored.login(
        username: 'teacher_abay',
        password: 'A-new-demo-password-123',
        role: UserRole.student,
      ),
      throwsA(isA<RoleMismatchFailure>()),
    );
    restored.recoverPassword(
      username: 'teacher_abay',
      securityAnswer: 'MEKELE',
      newPassword: 'Recovered-demo-password-123',
    );
    expect(
      (await restored.login(
        username: 'teacher_abay',
        password: 'Recovered-demo-password-123',
        role: UserRole.teacher,
      ))
          .specialization,
      'English',
    );
  });

  test(
      'parent link failures are clear and parent security/profile changes persist',
      () async {
    expect(
      () => repository.requestParentLink(
        parentUsername: 'parent_mengstu',
        studentUsername: 'missing_student',
      ),
      throwsA(
        isA<ParentLinkFailure>().having(
          (failure) => failure.message,
          'message',
          'Student Username not found',
        ),
      ),
    );
    final link = repository.parentLinks.single;
    repository.setParentLinkStatus(link.id, AccountStatus.suspended);
    final retried = repository.requestParentLink(
      parentUsername: 'parent_mengstu',
      studentUsername: 'seble',
    );
    expect(retried.status, AccountStatus.pending);

    repository.updateAccountProfile(
      username: 'parent_mengstu',
      fullName: 'Mengistu Updated',
      relation: 'Father',
    );
    repository.updateParentSecurityQuestion(
      username: 'parent_mengstu',
      securityQuestion: 'What city were you born in?',
      securityAnswer: 'Hawassa',
    );
    repository.changeParentPassword(
      username: 'parent_mengstu',
      currentPassword: 'password123',
      newPassword: 'A-new-parent-password-123',
    );

    final restored = InMemoryDemoRepository.restore();
    final parent = await restored.login(
      username: 'parent_mengstu',
      password: 'A-new-parent-password-123',
      role: UserRole.parent,
    );
    expect(parent.fullName, 'Mengistu Updated');
    expect(parent.relation, 'Father');
    expect(parent.role, UserRole.parent);
    expect(
      restored.recoveryQuestion('parent_mengstu').question,
      'What city were you born in?',
    );
  });

  test(
      'parent registration auto-links exact IDs and leaves other requests pending',
      () async {
    RegistrationEntity parentRegistration({
      required String username,
      required String studentUsername,
      String? parentId,
    }) =>
        RegistrationEntity(
          role: RegistrationRole.parent,
          fullName: 'Test Parent',
          username: username,
          email: '$username@example.edu',
          password: 'A-long-safe-password-123',
          securityQuestion: 'First school?',
          securityAnswer: 'Example answer',
          linkedStudentUsername: studentUsername,
          parentId: parentId,
        );

    final matched = repository.register(parentRegistration(
      username: 'matched_parent',
      studentUsername: 'seble',
      parentId: 'MAU-PARENT-001',
    ));
    expect(matched.status, 'active');
    expect(
      repository.parentLinks
          .singleWhere((link) => link.parentUsername == 'matched_parent')
          .status,
      AccountStatus.active,
    );

    final mismatched = repository.register(parentRegistration(
      username: 'mismatched_parent',
      studentUsername: 'seble',
      parentId: 'MAU-PARENT-999',
    ));
    expect(mismatched.status, 'pending');

    final noParentId = repository.register(parentRegistration(
      username: 'no_parent_id',
      studentUsername: 'seble',
    ));
    expect(noParentId.status, 'pending');

    final unresolved = repository.register(parentRegistration(
      username: 'unresolved_parent',
      studentUsername: 'student_to_be_added',
      parentId: 'MAU-PARENT-123',
    ));
    expect(unresolved.status, 'pending');
    expect(
      repository.parentLinks
          .singleWhere((link) => link.parentUsername == 'unresolved_parent')
          .studentUsername,
      'student_to_be_added',
    );

    final restored = InMemoryDemoRepository.restore();
    expect(
      restored.parentLinks
          .singleWhere((link) => link.parentUsername == 'unresolved_parent')
          .status,
      AccountStatus.pending,
    );
  });

  test('demo repository accepts Word files and rejects other extensions', () {
    repository.addMaterial(
      const DemoMaterial(
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: '',
        title: 'Recommendation letter',
        kind: 'Textbook',
        content: '',
        fileName: 'recommendation.doc',
      ),
    );
    expect(
      repository.materials
          .any((material) => material.fileName == 'recommendation.doc'),
      isTrue,
    );

    expect(
      () => repository.addMaterial(
        const DemoMaterial(
          subject: 'Mathematics',
          grade: 'Grade 8',
          chapter: '',
          title: 'Unsupported file',
          kind: 'Textbook',
          content: '',
          fileName: 'notes.txt',
        ),
      ),
      throwsA(isA<FormatException>()),
    );
  });

  test('study plans can be updated, reloaded, and deleted', () {
    final plan = repository.createStudyPlan(
      username: 'seble',
      subject: 'Mathematics',
      durationDays: 3,
      weakChapters: const ['Chapter 1'],
      guidance: 'Review the lesson.',
    );

    repository.updateStudyPlan(
      id: plan.id,
      durationDays: 7,
      guidance: 'Review and practice.',
    );

    final restored = InMemoryDemoRepository.restore();
    final savedPlan = restored.plansFor('seble').single;
    expect(savedPlan.durationDays, 7);
    expect(savedPlan.guidance, 'Review and practice.');

    restored.deleteStudyPlan(plan.id);
    expect(restored.plansFor('seble'), isEmpty);
    expect(InMemoryDemoRepository.restore().plansFor('seble'), isEmpty);
  });

  test('planner roadmap resources and day progress persist in Demo Mode', () {
    final plan = repository.createStudyPlan(
      username: 'seble',
      subject: 'Mathematics',
      durationDays: 3,
      weakChapters: const ['Fractions'],
      grade: 'Grade 8',
      weakTopic: 'Fractions - 25%',
      title: 'Three-day fractions plan',
      titleAm: 'የክፍልፋይ የሦስት ቀን ዕቅድ',
      weakTopicAm: 'ክፍልፋዮች - 25%',
      guidance: 'Follow the task order.',
      guidanceAm: 'የተግባሮቹን ቅደም ተከተል ይከተሉ።',
      weakChaptersAm: const ['ምዕራፍ 1፡ ክፍልፋዮች'],
      dailyFocus: const [
        'Review fractions',
        'Practice fractions',
        'Retry quiz'
      ],
      dailyFocusAm: const [
        'ክፍልፋዮችን ይከልሱ',
        'ክፍልፋዮችን ይለማመዱ',
        'ፈተናውን እንደገና ይስሩ',
      ],
      resourceIds: const ['book-1'],
      videoIds: const ['video-1'],
      quizIds: const ['quiz-1'],
    );
    repository.setStudyPlanDayCompleted(
      id: plan.id,
      day: 1,
      completed: true,
    );

    final restored = InMemoryDemoRepository.restore().plansFor('seble').single;
    expect(restored.grade, 'Grade 8');
    expect(restored.weakTopic, 'Fractions - 25%');
    expect(restored.weakTopicAm, 'ክፍልፋዮች - 25%');
    expect(restored.titleAm, 'የክፍልፋይ የሦስት ቀን ዕቅድ');
    expect(restored.guidanceAm, 'የተግባሮቹን ቅደም ተከተል ይከተሉ።');
    expect(restored.dailyFocusAm, hasLength(3));
    expect(restored.dailyTasksAm, hasLength(3));
    expect(restored.dailyTasksAm.first, contains('ክፍልፋዮችን ይከልሱ'));
    expect(restored.dailyFocus, hasLength(3));
    expect(restored.resourceIds, ['book-1']);
    expect(restored.videoIds, ['video-1']);
    expect(restored.quizIds, ['quiz-1']);
    expect(restored.completedDays, [1]);
  });

  test('managed quizzes accept Grade 8 only', () {
    repository.addQuiz(
      DemoQuiz(
        id: 'quiz-grade-8',
        subject: 'Mathematics',
        grade: 'Grade 8',
        title: 'Grade 8 quiz',
        chapter: 'Chapter 1',
        durationMinutes: 10,
        isPublished: false,
        createdAt: DateTime.utc(2025),
        createdBy: 'teacher_abay',
      ),
    );
    expect(
      () => repository.addQuiz(
        DemoQuiz(
          id: 'quiz-grade-9',
          subject: 'Mathematics',
          grade: 'Grade 9',
          title: 'Unsupported grade',
          chapter: 'Chapter 1',
          durationMinutes: 10,
          isPublished: false,
          createdAt: DateTime.utc(2025),
          createdBy: 'teacher_abay',
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      () => repository.addQuiz(
        DemoQuiz(
          id: 'quiz-grade-9',
          subject: 'Mathematics',
          grade: 'Grade 9',
          title: 'Unsupported grade',
          chapter: 'Chapter 1',
          durationMinutes: 10,
          isPublished: false,
          createdAt: DateTime.utc(2025),
          createdBy: 'teacher_abay',
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    expect(
      repository.quizzes
          .where((quiz) => quiz.id.startsWith('quiz-grade-'))
          .map((quiz) => quiz.grade)
          .toList(),
      ['Grade 8'],
    );
  });

  test('managed quizzes, MCQs, scoring, and remediation persist locally',
      () async {
    final quiz = DemoQuiz(
      id: 'quiz-offline-test',
      subject: 'Mathematics',
      grade: 'Grade 8',
      title: 'Number systems',
      chapter: 'Chapter 1',
      durationMinutes: 5,
      isPublished: false,
      createdAt: DateTime.utc(2025),
      createdBy: 'teacher_abay',
    );
    repository.addQuiz(quiz);
    repository.addQuestion(
      const DemoQuestion(
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1',
        prompt: 'Question one?',
        options: ['A', 'B', 'C', 'D'],
        correctIndex: 1,
        explanation: 'B is correct.',
        quizId: 'quiz-offline-test',
      ),
    );
    expect(
      () => repository.addQuestion(
        const DemoQuestion(
          subject: 'Mathematics',
          grade: 'Grade 8',
          chapter: 'Chapter 1',
          prompt: 'Incomplete question?',
          options: ['A', 'B', 'C'],
          correctIndex: 0,
          explanation: '',
          quizId: 'quiz-offline-test',
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    repository.addQuestion(
      const DemoQuestion(
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1',
        prompt: 'Question two?',
        options: ['A', 'B', 'C', 'D'],
        correctIndex: 2,
        explanation: 'C is correct.',
        quizId: 'quiz-offline-test',
      ),
    );
    final firstQuestion =
        repository.questions.firstWhere((item) => item.quizId == quiz.id);
    repository.updateQuestion(
      DemoQuestion(
        id: firstQuestion.id,
        subject: firstQuestion.subject,
        grade: firstQuestion.grade,
        chapter: firstQuestion.chapter,
        prompt: firstQuestion.prompt,
        options: firstQuestion.options,
        correctIndex: firstQuestion.correctIndex,
        explanation: 'Updated explanation.',
        quizId: quiz.id,
      ),
    );
    repository.updateQuiz(
      DemoQuiz(
        id: quiz.id,
        subject: quiz.subject,
        grade: quiz.grade,
        title: quiz.title,
        chapter: quiz.chapter,
        durationMinutes: quiz.durationMinutes,
        isPublished: true,
        createdAt: quiz.createdAt,
        createdBy: quiz.createdBy,
      ),
    );
    final result = repository.submitQuiz(
      username: 'seble',
      subject: 'Mathematics',
      answers: const [0, 0],
      quizId: quiz.id,
    );
    expect(result.percentage, 0);
    expect(result.quizTitle, 'Number systems');
    expect(repository.plansFor('seble').last.weakChapters, ['Chapter 1']);
    final remediation = repository.plansFor('seble').last;
    expect(remediation.guidanceAm, isNotEmpty);
    expect(remediation.weakTopicAm, contains('ምዕራፍ 1'));
    expect(remediation.dailyTasksAm, isNotEmpty);
    expect(remediation.dailyTasksAm.first, contains('ምዕራፍ 1'));

    final restored = InMemoryDemoRepository.restore();
    expect(restored.quizzes.any((item) => item.id == quiz.id), isTrue);
    expect(
      restored.questions.where((item) => item.quizId == quiz.id),
      hasLength(2),
    );
    expect(restored.resultsFor('seble').last.quizId, quiz.id);
    expect(restored.plansFor('seble').last.weakChapters, ['Chapter 1']);

    final restoredFirstQuestion =
        restored.questions.firstWhere((item) => item.quizId == quiz.id);
    expect(restoredFirstQuestion.explanation, 'Updated explanation.');
    final restoredSecondQuestion =
        restored.questions.lastWhere((item) => item.quizId == quiz.id);
    restored.deleteQuestion(restoredFirstQuestion.id);
    restored.deleteQuestion(restoredSecondQuestion.id);
    expect(
      restored.quizzes.firstWhere((item) => item.id == quiz.id).isPublished,
      isFalse,
    );
    restored.deleteQuiz(quiz.id);
    expect(restored.quizzes.any((item) => item.id == quiz.id), isFalse);
    expect(
      restored.questions.any((item) => item.quizId == quiz.id),
      isFalse,
    );
  });

  test('Past Exam metadata, MCQs, and student results persist separately', () {
    final exam = DemoQuiz(
      id: 'past-exam-2016',
      subject: 'Mathematics',
      grade: 'Grade 8',
      title: '2016 E.C. Ministry Exam',
      chapter: '2016 E.C.',
      durationMinutes: 60,
      isPublished: false,
      createdAt: DateTime.utc(2025),
      createdBy: 'teacher_abay',
      examType: 'PAST_EXAM',
      examYear: '2016 E.C.',
    );
    repository.addQuiz(exam);
    expect(
      () => repository.addQuiz(
        DemoQuiz(
          id: 'past-exam-grade-9',
          subject: 'Mathematics',
          grade: 'Grade 9',
          title: 'Unsupported Past Exam',
          chapter: '2016 E.C.',
          durationMinutes: 60,
          isPublished: false,
          createdAt: DateTime.utc(2025),
          createdBy: 'teacher_abay',
          examType: 'PAST_EXAM',
          examYear: '2016 E.C.',
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    repository.addQuestion(
      const DemoQuestion(
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: '2016 E.C.',
        prompt: 'What is 2 + 2?',
        options: ['3', '4', '5', '6'],
        correctIndex: 1,
        explanation: 'Two plus two is four.',
        assessmentType: 'Past Exam',
        quizId: 'past-exam-2016',
      ),
    );
    final question =
        repository.questions.singleWhere((item) => item.quizId == exam.id);
    repository.updateQuestion(
      DemoQuestion(
        id: question.id,
        subject: question.subject,
        grade: question.grade,
        chapter: question.chapter,
        prompt: question.prompt,
        options: question.options,
        correctIndex: question.correctIndex,
        explanation: 'Updated: two plus two is four.',
        assessmentType: question.assessmentType,
        quizId: question.quizId,
      ),
    );
    repository.updateQuiz(
      DemoQuiz(
        id: exam.id,
        subject: exam.subject,
        grade: exam.grade,
        title: exam.title,
        chapter: exam.chapter,
        durationMinutes: exam.durationMinutes,
        isPublished: true,
        createdAt: exam.createdAt,
        createdBy: exam.createdBy,
        examType: exam.examType,
        examYear: exam.examYear,
      ),
    );
    expect(
      () => repository.addMaterial(
        const DemoMaterial(
          subject: 'Mathematics',
          grade: 'Grade 9',
          chapter: 'Chapter 2',
          title: 'Unsupported grade video',
          kind: 'Video URL',
          content: 'https://youtu.be/abcdefghijk',
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    repository.addMaterial(
      const DemoMaterial(
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: '2016 E.C.',
        examYear: '2016 E.C.',
        title: '2016 E.C. Ministry Exam Paper',
        kind: 'Past Exam',
        content: '',
        fileName: 'ministry-exam.docx',
        fileDataBase64: 'ZmlsZSBkb2N4',
      ),
    );

    final result = repository.submitQuiz(
      username: 'seble',
      subject: 'Mathematics',
      assessmentType: 'Past Exam',
      quizId: exam.id,
      answers: const [0],
    );
    final restored = InMemoryDemoRepository.restore();

    expect(repository.quizzes.any((quiz) => quiz.id == exam.id), isFalse);
    expect(
      restored.pastExams
          .singleWhere((quiz) => quiz.id == 'past-exam-2016')
          .examYear,
      '2016 E.C.',
    );
    expect(
      restored.materials
          .singleWhere((material) => material.kind == 'Past Exam')
          .examYear,
      '2016 E.C.',
    );
    expect(
      restored.pastExams
          .singleWhere((quiz) => quiz.id == 'past-exam-2016')
          .isPublished,
      isTrue,
    );
    expect(
      restored.questions
          .singleWhere((question) => question.quizId == exam.id)
          .assessmentType,
      'Past Exam',
    );
    expect(
      restored.questions
          .singleWhere((question) => question.quizId == exam.id)
          .explanation,
      'Updated: two plus two is four.',
    );
    final restoredPaper = restored.materials
        .singleWhere((material) => material.kind == 'Past Exam');
    expect(restoredPaper.fileName, 'ministry-exam.docx');
    expect(restoredPaper.fileDataBase64, 'ZmlsZSBkb2N4');
    expect(restored.resultsFor('seble').last.quizId, exam.id);
    expect(result.percentage, 0);
    expect(restored.plansFor('seble').last.weakChapters, ['2016 E.C.']);
    restored.deleteQuestion(
      restored.questions
          .singleWhere((question) => question.quizId == exam.id)
          .id,
    );
    expect(
      restored.questions.any((question) => question.quizId == exam.id),
      isFalse,
    );
  });

  test('YouTube video metadata persists and supports local CRUD', () {
    expect(
      () => repository.addMaterial(
        const DemoMaterial(
          subject: 'Mathematics',
          grade: 'Grade 8',
          chapter: 'Chapter 2',
          title: 'Invalid video',
          kind: 'Video URL',
          content: 'https://youtube.com/watch?v=short',
        ),
      ),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          'Invalid URL Format',
        ),
      ),
    );
    repository.addMaterial(
      const DemoMaterial(
        id: 'video-grade-8',
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 2',
        title: 'Fractions lesson',
        kind: 'Video URL',
        content: 'https://youtu.be/abcdefghijk',
        description: 'Introduction to fractions',
        durationSeconds: 240,
        thumbnailUrl: 'https://img.youtube.com/vi/abcdefghijk/hqdefault.jpg',
      ),
    );

    var restored = InMemoryDemoRepository.restore();
    var video = restored.materials.singleWhere(
      (item) => item.id == 'video-grade-8',
    );
    expect(video.grade, 'Grade 8');
    expect(video.durationSeconds, 240);
    expect(video.description, 'Introduction to fractions');
    expect(
      video.thumbnailUrl,
      'https://img.youtube.com/vi/abcdefghijk/hqdefault.jpg',
    );

    restored.updateMaterial(
      DemoMaterial(
        id: video.id,
        subject: video.subject,
        grade: 'Grade 8',
        chapter: video.chapter,
        title: 'Updated fractions lesson',
        kind: video.kind,
        content: video.content,
        description: video.description,
        durationSeconds: 300,
        thumbnailUrl: video.thumbnailUrl,
      ),
    );
    restored = InMemoryDemoRepository.restore();
    video = restored.materials.singleWhere(
      (item) => item.id == 'video-grade-8',
    );
    expect(video.grade, 'Grade 8');
    expect(video.title, 'Updated fractions lesson');
    expect(video.durationSeconds, 300);

    restored.deleteMaterial(video.id);
    expect(
      InMemoryDemoRepository.restore()
          .materials
          .where((item) => item.id == 'video-grade-8'),
      isEmpty,
    );
  });

  test('registered accounts wait for admin approval before login', () async {
    repository.register(
      const RegistrationEntity(
        role: RegistrationRole.student,
        fullName: 'Demo Learner',
        username: 'demo_learner',
        email: 'demo.learner@example.edu',
        password: 'long-password-123',
        securityQuestion: 'What was the name of your first school?',
        securityAnswer: 'Example School',
        gradeSection: 'Grade 8',
      ),
    );

    expect(
      repository.accounts
          .singleWhere((account) => account.user.username == 'demo_learner')
          .user
          .status,
      AccountStatus.pending,
    );
    await expectLater(
      repository.login(
        username: 'demo_learner',
        password: 'long-password-123',
        role: UserRole.student,
      ),
      throwsA(isA<PendingApprovalFailure>()),
    );

    final admin = DemoAdminRepository(repository);
    final learnerAccount = (await admin.loadUsers(role: UserRole.student))
        .singleWhere((user) => user.username == 'demo_learner');
    await expectLater(
      admin.setUserStatus(learnerAccount.id, AccountStatus.active),
      throwsA(isA<StateError>()),
    );
    await admin.setUserStatus(
      learnerAccount.id,
      AccountStatus.active,
      gradeSection: 'Grade 8 / Section A',
    );
    final learner = await repository.login(
      username: 'demo_learner',
      password: 'long-password-123',
      role: UserRole.student,
    );
    expect(learner.username, 'demo_learner');
    expect(
      repository.accounts
          .singleWhere((account) => account.user.username == 'demo_learner')
          .gradeSection,
      'Grade 8 / Section A',
    );
    await admin.setUserStatus(learnerAccount.id, AccountStatus.suspended);
    await expectLater(
      repository.login(
        username: 'demo_learner',
        password: 'long-password-123',
        role: UserRole.student,
      ),
      throwsA(isA<AccountSuspendedFailure>()),
    );
  });

  test('Admin can review submitted registration details', () async {
    repository.register(
      const RegistrationEntity(
        role: RegistrationRole.student,
        fullName: 'Registration Review Student',
        username: 'registration_review',
        email: 'review.student@example.edu',
        password: 'long-password-123',
        securityQuestion: 'First school?',
        securityAnswer: 'Example School',
        gradeSection: 'Grade 8 / Section A',
        gender: 'Female',
        proofReference: 'STUDENT-SLIP-42',
        parentId: 'PARENT-42',
      ),
    );

    final user = (await DemoAdminRepository(repository)
            .loadUsers(role: UserRole.student))
        .singleWhere((item) => item.username == 'registration_review');

    expect(user.email, 'review.student@example.edu');
    expect(user.gender, 'Female');
    expect(user.proofReference, 'STUDENT-SLIP-42');
    expect(user.parentId, 'PARENT-42');
  });

  test('student registration stays pending until an admin confirms grade',
      () async {
    final admin = DemoAdminRepository(repository);
    await admin.saveSettings(
      const AdminPlatformSettings(
        atRiskThreshold: 65,
        approvalRequired: false,
        sessionCacheMinutes: 1440,
      ),
    );

    expect(repository.atRiskThreshold, 65);
    final receipt = repository.register(
      const RegistrationEntity(
        role: RegistrationRole.student,
        fullName: 'Auto Approved Learner',
        username: 'approved_learner',
        email: 'approved.learner@example.edu',
        password: 'long-password-123',
        securityQuestion: 'What was the name of your first school?',
        securityAnswer: 'Example School',
        gradeSection: 'Grade 8',
      ),
    );

    expect(receipt.status, 'pending');
    await expectLater(
      repository.login(
        username: 'approved_learner',
        password: 'long-password-123',
        role: UserRole.student,
      ),
      throwsA(isA<PendingApprovalFailure>()),
    );

    final parentReceipt = repository.register(
      const RegistrationEntity(
        role: RegistrationRole.parent,
        fullName: 'Demo Parent',
        username: 'demo_parent',
        email: 'demo.parent@example.edu',
        password: 'long-password-123',
        securityQuestion: 'What was the name of your first school?',
        securityAnswer: 'Example School',
        linkedStudentUsername: 'seble',
        parentId: 'MAU-PARENT-001',
      ),
    );
    expect(parentReceipt.status, 'active');
  });

  test('teacher materials and MCQs are restricted to the assigned grade', () {
    repository.addMaterial(
      const DemoMaterial(
        subject: 'Mathematics',
        chapter: 'Chapter 8',
        title: 'Teacher note',
        kind: 'PDF',
        content: 'Notes',
      ),
    );
    repository.addQuestion(
      const DemoQuestion(
        subject: 'Mathematics',
        chapter: 'Chapter 8',
        prompt: '2 + 2 = ?',
        options: ['3', '4'],
        correctIndex: 1,
        explanation: 'Add the two values.',
      ),
    );
    expect(
      () => repository.addQuestion(
        const DemoQuestion(
          subject: 'Mathematics',
          chapter: 'Chapter 1: Algebra',
          prompt: 'Grade 9 question',
          options: ['A', 'B'],
          correctIndex: 0,
          explanation: 'This is outside the supported grade.',
          grade: 'Grade 9',
        ),
      ),
      throwsA(isA<FormatException>()),
    );
    repository.addQuestion(
      const DemoQuestion(
        subject: 'Mathematics',
        chapter: 'Chapter 1: Number Systems',
        prompt: 'Past exam question',
        options: ['A', 'B', 'C', 'D'],
        correctIndex: 1,
        explanation: 'This belongs to a past exam set.',
        assessmentType: 'Past Exam',
      ),
    );

    expect(repository.materials.last.title, 'Teacher note');
    final result = repository.submitQuiz(
      username: 'seble',
      subject: 'Mathematics',
      answers: [1, 2, 0],
    );
    expect(result.total, 3);
    expect(result.score, 2);
  });

  test('teacher material, MCQ, and study plan updates survive restoration', () {
    repository.addMaterial(
      const DemoMaterial(
        id: 'teacher-material-test',
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1: Number Systems',
        title: 'Uploaded textbook',
        kind: 'Textbook',
        content: '',
        fileName: 'textbook.pdf',
        fileDataBase64: 'JVBERi0xLjQ=',
      ),
    );
    repository.updateMaterial(
      const DemoMaterial(
        id: 'teacher-material-test',
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1: Number Systems',
        title: 'Updated textbook',
        kind: 'Textbook',
        content: '',
        fileName: 'updated-textbook.docx',
        fileDataBase64: 'JVBERi0xLjQgdXBkYXRlZA==',
      ),
    );
    repository.addQuestion(
      const DemoQuestion(
        id: 'teacher-past-exam-test',
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1: Number Systems',
        prompt: 'Past exam question',
        options: ['A', 'B', 'C', 'D'],
        correctIndex: 2,
        explanation: 'Review the number system rules.',
        assessmentType: 'Past Exam',
      ),
    );
    repository.updateQuestion(
      const DemoQuestion(
        id: 'teacher-past-exam-test',
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1: Number Systems',
        prompt: 'Updated past exam question',
        options: ['A', 'B', 'C', 'D'],
        correctIndex: 2,
        explanation: 'Review the updated number system rules.',
        assessmentType: 'Past Exam',
      ),
    );
    repository.addQuestion(
      const DemoQuestion(
        id: 'teacher-deleted-question-test',
        subject: 'Mathematics',
        chapter: 'Chapter 2',
        prompt: 'Question to delete',
        options: ['A', 'B'],
        correctIndex: 0,
        explanation: '',
      ),
    );
    repository.createStudyPlan(
      username: 'seble',
      subject: 'Mathematics',
      durationDays: 7,
      weakChapters: const ['Chapter 1: Number Systems'],
      guidance: 'Review the uploaded textbook and retry the chapter quiz.',
      resourceIds: const ['teacher-material-test'],
    );
    repository.deleteMaterial('material-1');
    repository.deleteQuestion('question-1');
    repository.deleteQuestion('teacher-deleted-question-test');

    final restored = InMemoryDemoRepository.restore();
    final material = restored.materials
        .singleWhere((item) => item.id == 'teacher-material-test');
    final question = restored.questions
        .singleWhere((item) => item.id == 'teacher-past-exam-test');
    final plan = restored.plansFor('seble').single;

    expect(material.title, 'Updated textbook');
    expect(material.fileName, 'updated-textbook.docx');
    expect(material.fileDataBase64, 'JVBERi0xLjQgdXBkYXRlZA==');
    expect(question.assessmentType, 'Past Exam');
    expect(question.prompt, 'Updated past exam question');
    expect(question.explanation, 'Review the updated number system rules.');
    expect(plan.durationDays, 7);
    expect(plan.guidance,
        'Review the uploaded textbook and retry the chapter quiz.');
    expect(plan.resourceIds, ['teacher-material-test']);
    expect(restored.materials.any((item) => item.id == 'material-1'), isFalse);
    expect(restored.questions.any((item) => item.id == 'question-1'), isFalse);
    expect(
      restored.questions
          .any((item) => item.id == 'teacher-deleted-question-test'),
      isFalse,
    );
  });

  test('demo quiz only includes active students’ administrator-assigned grade',
      () {
    repository.register(
      const RegistrationEntity(
        role: RegistrationRole.student,
        fullName: 'Pending Learner',
        username: 'pending_learner',
        email: 'pending.learner@example.edu',
        password: 'long-password-123',
        securityQuestion: 'What was the name of your first school?',
        securityAnswer: 'Example School',
        gradeSection: 'Grade 8',
      ),
    );

    expect(
      () => repository.submitQuiz(
        username: 'pending_learner',
        subject: 'Mathematics',
        answers: const [],
      ),
      throwsA(isA<AuthServiceFailure>()),
    );
    final gradeEightQuiz = repository.quizzes.singleWhere(
      (quiz) => quiz.id == 'mau-assessment-g8-mathematics-chapter-1',
    );
    final result = repository.submitQuiz(
      username: 'seble',
      subject: 'Mathematics',
      answers: const [],
      quizId: gradeEightQuiz.id,
    );
    expect(result.total, 4);
  });

  test('deleting a student removes quiz results and parent link', () {
    repository.submitQuiz(
      username: 'seble',
      subject: 'Mathematics',
      answers: [1, 2, 0],
    );

    repository.deleteAccount('seble');

    expect(repository.resultsFor('seble'), isEmpty);
    expect(
      repository.accounts
          .singleWhere((account) => account.user.username == 'parent_mengstu')
          .linkedStudentUsername,
      isNull,
    );
  });

  test('admin changes survive repository restoration', () async {
    final admin = DemoAdminRepository(repository);
    repository.register(
      const RegistrationEntity(
        role: RegistrationRole.student,
        fullName: 'Persistent Learner',
        username: 'persistent_learner',
        email: 'persistent.learner@example.edu',
        password: 'long-password-123',
        securityQuestion: 'What was the name of your first school?',
        securityAnswer: 'Example School',
        gradeSection: 'Grade 8',
      ),
    );
    final learner = (await admin.loadUsers(role: UserRole.student))
        .singleWhere((user) => user.username == 'persistent_learner');
    await admin.setUserStatus(
      learner.id,
      AccountStatus.active,
      gradeSection: 'Grade 8 / Section B',
    );
    await admin.recordScores([
      AdminScoreDraft(
        studentUserId: learner.id,
        subject: 'Mathematics',
        assessment: 'Unit test',
        score: 82,
        maximumScore: 100,
      ),
      AdminScoreDraft(
        studentUserId: learner.id,
        subject: 'English',
        assessment: 'Reading test',
        score: 76,
        maximumScore: 100,
      ),
    ]);

    repository.register(
      const RegistrationEntity(
        role: RegistrationRole.parent,
        fullName: 'Persistent Parent',
        username: 'persistent_parent',
        email: 'persistent.parent@example.edu',
        password: 'long-password-123',
        securityQuestion: 'What was the name of your first school?',
        securityAnswer: 'Example School',
        linkedStudentUsername: 'persistent_learner',
      ),
    );
    final parent = (await admin.loadUsers(role: UserRole.parent))
        .singleWhere((user) => user.username == 'persistent_parent');
    await admin.setUserStatus(parent.id, AccountStatus.active);
    final parentLink = (await admin.loadParentStudentLinks())
        .singleWhere((link) => link.parentUsername == 'persistent_parent');
    await admin.setLinkStatus(parentLink.id, AccountStatus.active);

    await admin.createTeacher(
      fullName: 'Persistent Teacher',
      username: 'persistent_teacher',
      email: 'persistent.teacher@example.edu',
      password: 'initial-password-123',
      department: 'General Science',
    );
    final teacher = (await admin.loadUsers(role: UserRole.teacher))
        .singleWhere((user) => user.username == 'persistent_teacher');
    await admin.resetPassword(teacher.id, 'temporary-password-123');
    await admin.createTeacher(
      fullName: 'Deleted Teacher',
      username: 'deleted_teacher',
      email: 'deleted.teacher@example.edu',
      password: 'initial-password-123',
      department: 'General Science',
    );
    final deletedTeacher = (await admin.loadUsers(role: UserRole.teacher))
        .singleWhere((user) => user.username == 'deleted_teacher');
    await admin.deleteUser(deletedTeacher.id);

    await admin.saveSettings(
      const AdminPlatformSettings(
        atRiskThreshold: 62,
        approvalRequired: false,
        sessionCacheMinutes: 360,
      ),
    );

    final restoredDemo = InMemoryDemoRepository.restore();
    final restoredAdmin = DemoAdminRepository(restoredDemo);
    final restoredLearner =
        (await restoredAdmin.loadUsers(role: UserRole.student))
            .singleWhere((user) => user.username == 'persistent_learner');

    expect(restoredLearner.status, AccountStatus.active);
    expect(restoredLearner.gradeSection, 'Grade 8 / Section B');
    expect(
      await restoredAdmin.loadScores(studentUserId: learner.id),
      hasLength(2),
    );
    final restoredParent =
        (await restoredAdmin.loadUsers(role: UserRole.parent))
            .singleWhere((user) => user.username == 'persistent_parent');
    expect(restoredParent.status, AccountStatus.active);
    expect(
      (await restoredAdmin.loadParentStudentLinks())
          .singleWhere((link) => link.parentUsername == 'persistent_parent')
          .status,
      AccountStatus.active,
    );
    final restoredTeacher =
        (await restoredAdmin.loadUsers(role: UserRole.teacher))
            .singleWhere((user) => user.username == 'persistent_teacher');
    expect(restoredTeacher.mustChangePassword, isTrue);
    expect(
      (await restoredAdmin.loadUsers(role: UserRole.teacher))
          .any((user) => user.username == 'deleted_teacher'),
      isFalse,
    );
    final signedInTeacher = await restoredDemo.login(
      username: 'persistent_teacher',
      password: 'temporary-password-123',
      role: UserRole.teacher,
    );
    expect(signedInTeacher.mustChangePassword, isTrue);
    final restoredSettings = await restoredAdmin.loadSettings();
    expect(restoredSettings.atRiskThreshold, 62);
    expect(restoredSettings.approvalRequired, isFalse);
    expect(restoredSettings.sessionCacheMinutes, 360);
    expect(
      restoredDemo.accounts
          .singleWhere((account) => account.user.username == 'seble')
          .user
          .sessionCacheMinutes,
      360,
    );
  });
}
