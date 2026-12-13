import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:saamep_frontend/features/admin/data/repositories/demo_admin_repository.dart';
import 'package:saamep_frontend/features/admin/presentation/providers/admin_provider.dart';
import 'package:saamep_frontend/features/auth/data/repositories/demo_auth_repository.dart';
import 'package:saamep_frontend/features/auth/domain/entities/auth_user_entity.dart';
import 'package:saamep_frontend/features/auth/domain/entities/registration_entity.dart';
import 'package:saamep_frontend/features/auth/domain/failures/auth_failures.dart';
import 'package:saamep_frontend/features/demo/data/demo_persistence.dart';
import 'package:saamep_frontend/features/demo/data/in_memory_demo_repository.dart';
import 'package:saamep_frontend/features/demo/domain/demo_entities.dart';
import 'package:saamep_frontend/features/demo/presentation/providers/demo_provider.dart';

void main() {
  test('Demo roles share approvals, links, content, results, and study plans',
      () async {
    final directory =
        await Directory.systemTemp.createTemp('saamep-shared-demo-flow-');
    await initializeDemoPersistence(directoryPath: directory.path);
    addTearDown(() => directory.delete(recursive: true));

    final store = InMemoryDemoRepository();
    final adminAuth = DemoAuthRepository(demoRepository: store);
    final teacherAuth = DemoAuthRepository(demoRepository: store);
    final studentAuth = DemoAuthRepository(demoRepository: store);
    final parentAuth = DemoAuthRepository(demoRepository: store);
    final demoProvider = DemoProvider(repository: store);
    final adminProvider = AdminProvider(
      repository: DemoAdminRepository(store),
      sharedStore: store,
    );
    addTearDown(demoProvider.dispose);
    addTearDown(adminProvider.dispose);

    await adminProvider.load();
    expect(
      (await adminAuth.login(
        username: 'admin_mau',
        password: 'password123',
        selectedRole: UserRole.admin,
      ))
          .role,
      UserRole.admin,
    );

    final studentRegistration = store.register(
      const RegistrationEntity(
        role: RegistrationRole.student,
        fullName: 'Chain Student',
        username: 'chain_student',
        email: 'chain.student@example.edu',
        password: 'student-pass',
        securityQuestion: 'First school?',
        securityAnswer: 'MAU',
        gradeSection: 'Grade 8',
      ),
    );
    expect(studentRegistration.status, 'pending');
    await expectLater(
      studentAuth.login(
        username: 'chain_student',
        password: 'student-pass',
        selectedRole: UserRole.student,
      ),
      throwsA(isA<PendingApprovalFailure>()),
    );

    final studentAccount = store.accounts.singleWhere(
      (account) => account.user.username == 'chain_student',
    );
    await adminProvider.setUserStatus(
      studentAccount.user.id,
      AccountStatus.active,
      gradeSection: 'Grade 8 / Section A',
    );

    store.register(
      const RegistrationEntity(
        role: RegistrationRole.parent,
        fullName: 'Chain Parent',
        username: 'chain_parent',
        email: 'chain.parent@example.edu',
        password: 'parent-pass',
        securityQuestion: 'First school?',
        securityAnswer: 'MAU',
        linkedStudentUsername: 'chain_student',
      ),
    );
    final parentAccount = store.accounts.singleWhere(
      (account) => account.user.username == 'chain_parent',
    );
    await adminProvider.setUserStatus(
      parentAccount.user.id,
      AccountStatus.active,
    );
    final link = await adminProvider.createParentStudentLink(
      parentUserId: parentAccount.user.id,
      studentUserId: studentAccount.user.id,
    );
    await adminProvider.setLinkStatus(link.id, AccountStatus.active);

    expect(
      demoProvider.parentLinks.any(
        (item) =>
            item.parentUsername == 'chain_parent' &&
            item.studentUsername == 'chain_student' &&
            item.status == AccountStatus.active,
      ),
      isTrue,
    );

    expect(
      (await teacherAuth.login(
        username: 'teacher_abay',
        password: 'password123',
        selectedRole: UserRole.teacher,
      ))
          .role,
      UserRole.teacher,
    );
    demoProvider.addMaterial(
      const DemoMaterial(
        id: 'chain-book',
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1',
        title: 'Number systems',
        kind: 'Textbook',
        content: 'Whole numbers and fractions.',
      ),
    );
    demoProvider.addQuiz(
      DemoQuiz(
        id: 'chain-quiz',
        subject: 'Mathematics',
        grade: 'Grade 8',
        title: 'Number systems check',
        chapter: 'Chapter 1',
        durationMinutes: 10,
        isPublished: false,
        createdAt: DateTime.utc(2025),
        createdBy: 'teacher_abay',
      ),
    );
    demoProvider.addQuestion(
      const DemoQuestion(
        id: 'chain-question',
        subject: 'Mathematics',
        grade: 'Grade 8',
        chapter: 'Chapter 1',
        prompt: 'Which is a whole number?',
        options: ['1/2', '3', '2/5', '1/3'],
        correctIndex: 1,
        explanation: 'Three is a whole number.',
        quizId: 'chain-quiz',
      ),
    );
    demoProvider.updateQuiz(
      DemoQuiz(
        id: 'chain-quiz',
        subject: 'Mathematics',
        grade: 'Grade 8',
        title: 'Number systems check',
        chapter: 'Chapter 1',
        durationMinutes: 10,
        isPublished: true,
        createdAt: DateTime.utc(2025),
        createdBy: 'teacher_abay',
      ),
    );
    expect(
        demoProvider.materials.any((item) => item.id == 'chain-book'), isTrue);
    expect(demoProvider.quizzes.any((item) => item.id == 'chain-quiz'), isTrue);

    final student = await studentAuth.login(
      username: 'chain_student',
      password: 'student-pass',
      selectedRole: UserRole.student,
    );
    expect(student.gradeSection, 'Grade 8 / Section A');
    final result = demoProvider.submitQuiz(
      username: student.username,
      subject: 'Mathematics',
      answers: const [0],
      quizId: 'chain-quiz',
    );
    expect(result.percentage, lessThan(50));
    expect(demoProvider.plansFor(student.username).single.durationDays, 7);

    for (var attempt = 0;
        attempt < 10 &&
            !adminProvider.scores.any(
              (score) => score.studentUsername == student.username,
            );
        attempt++) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(
      adminProvider.scores.any(
        (score) =>
            score.studentUsername == student.username &&
            score.percentage == result.percentage,
      ),
      isTrue,
    );
    expect(
      adminProvider
          .filteredUsers(atRiskOnly: true)
          .any((user) => user.username == student.username),
      isTrue,
    );

    final parent = await parentAuth.login(
      username: 'chain_parent',
      password: 'parent-pass',
      selectedRole: UserRole.parent,
    );
    final childUsernames = demoProvider.parentLinks
        .where(
          (item) =>
              item.parentUsername == parent.username &&
              item.status == AccountStatus.active,
        )
        .map((item) => item.studentUsername);
    expect(childUsernames, contains(student.username));
    expect(demoProvider.resultsFor(student.username).single.percentage, 0);
    final plan = demoProvider.plansFor(student.username).single;
    demoProvider.setStudyPlanDayCompleted(
      id: plan.id,
      day: 1,
      completed: true,
    );
    expect(
      demoProvider.plansFor(student.username).single.completedDayCount,
      1,
    );
  });
}
