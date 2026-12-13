import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/files/file_download_helper.dart';
import '../../../core/files/structured_book_pdf.dart';
import '../../../core/learning/grade8_subjects.dart';
import '../../../core/theme/appearance_provider.dart';
import '../../../core/video/youtube_video.dart';
import '../../../core/widgets/subject_summary_pill.dart';
import '../../../core/widgets/dashboard_chrome.dart';
import '../../auth/domain/entities/auth_user_entity.dart';
import '../../auth/domain/failures/auth_failures.dart';
import '../../auth/presentation/navigation/user_role_presentation.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../domain/learning_entities.dart';
import 'external_launcher.dart';
import 'exam_taking_screen.dart';
import 'material_file_picker.dart';
import 'providers/learning_provider.dart';
import 'regional_mock_exam_portal.dart';
import 'student_regional_results_screen.dart';
import '../domain/regional_results.dart';
import 'student_book_reader.dart';
import 'youtube_video_player.dart';

class LearningDashboardScreen extends StatefulWidget {
  const LearningDashboardScreen({super.key, required this.role});

  final UserRole role;

  @override
  State<LearningDashboardScreen> createState() =>
      _LearningDashboardScreenState();
}

class _LearningDashboardScreenState extends State<LearningDashboardScreen> {
  int _teacherTabIndex = 0;
  int _parentTabIndex = 0;
  int _studentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<LearningProvider>().load(widget.role);
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final sections = switch (widget.role) {
      UserRole.student => const [
          'Subjects',
          'Analytics',
          'Study Plan',
          'Profile',
          'Results / ውጤቶች',
        ],
      UserRole.teacher => const ['Dashboard', 'Profile'],
      UserRole.parent => const [
          'Children',
          'Progress',
          'Study Plan',
          'Profile'
        ],
      UserRole.admin => const <String>[],
    };
    final selectedIndex = switch (widget.role) {
      UserRole.student => _studentTabIndex,
      UserRole.teacher => _teacherTabIndex,
      UserRole.parent => _parentTabIndex,
      UserRole.admin => 0,
    };
    return Scaffold(
      appBar: DashboardChromeHeader(
        title: widget.role == UserRole.student
            ? 'SAAMEP'
            : '${context.tr(widget.role.label)} ${context.tr('Dashboard')}',
        sections: sections,
        selectedIndex: selectedIndex,
        showMenuButton: widget.role == UserRole.student,
        menuTooltip: context.tr('Open student navigation'),
        onSectionSelected: (index) {
          setState(() {
            switch (widget.role) {
              case UserRole.student:
                _studentTabIndex = index;
                break;
              case UserRole.teacher:
                _teacherTabIndex = index;
                break;
              case UserRole.parent:
                _parentTabIndex = index;
                break;
              case UserRole.admin:
                break;
            }
          });
        },
        onSignOut: _logout,
        actions: [
          if (widget.role == UserRole.student)
            Consumer<LearningProvider>(
              builder: (context, provider, _) => IconButton(
                tooltip: provider.errorMessage == null
                    ? context.tr('Sync learning progress')
                    : context.tr(
                        'Some learning data may be cached offline. Tap to sync.',
                      ),
                onPressed: provider.isRefreshing
                    ? null
                    : () => _syncStudentData(provider),
                icon: Icon(
                  provider.errorMessage == null
                      ? Icons.cloud_done_outlined
                      : Icons.cloud_off_outlined,
                ),
              ),
            ),
          if (widget.role == UserRole.student)
            IconButton(
              tooltip: context.tr('Open student profile'),
              onPressed: () => setState(() => _studentTabIndex = 3),
              icon: const Icon(Icons.person_outline),
            ),
          if (widget.role == UserRole.parent)
            IconButton(
              tooltip: context.tr(
                context.watch<AppearanceProvider>().highContrast
                    ? 'Turn high contrast off'
                    : 'Turn high contrast on',
              ),
              onPressed: () {
                final appearance = context.read<AppearanceProvider>();
                unawaited(appearance
                    .setHighContrast(!appearance.highContrast)
                    .catchError((Object error) {
                  if (mounted) _message(_errorText(error));
                }));
              },
              icon: const Icon(Icons.contrast_outlined),
            ),
          Consumer<LearningProvider>(
            builder: (context, provider, _) => IconButton(
              tooltip: context.tr('Refresh learning data'),
              onPressed:
                  provider.isRefreshing ? null : () => _refresh(provider),
              icon: provider.isRefreshing
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    )
                  : const Icon(Icons.refresh),
            ),
          ),
        ],
      ),
      body: DashboardChromeBody(
        child: Consumer<LearningProvider>(
          builder: (context, provider, _) {
            if (provider.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }
            if (provider.errorMessage != null && _hasNoData(provider)) {
              return _LoadError(
                message: provider.errorMessage!,
                onRetry: () => provider.load(widget.role),
              );
            }
            return switch (widget.role) {
              UserRole.student => _StudentLearningScreen(
                  user: user,
                  provider: provider,
                  selectedTab: _studentTabIndex,
                  onSelectTab: (index) =>
                      setState(() => _studentTabIndex = index),
                  onLogout: _logout,
                ),
              UserRole.teacher => _TeacherLearningScreen(
                  user: user,
                  provider: provider,
                  profileOnly: _teacherTabIndex == 1,
                ),
              UserRole.parent => _ParentLearningScreen(
                  provider: provider,
                  selectedTab: _parentTabIndex,
                  onSelectTab: (index) =>
                      setState(() => _parentTabIndex = index),
                  onLogout: _logout,
                ),
              UserRole.admin => Center(
                  child: Text(
                    context.tr(
                      'Use the System Admin panel for administration.',
                    ),
                  ),
                ),
            };
          },
        ),
      ),
      drawer: widget.role == UserRole.student
          ? Drawer(
              child: SafeArea(
                child: ListView(
                  padding: EdgeInsets.zero,
                  children: [
                    DrawerHeader(
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Icon(Icons.school_outlined, size: 32),
                            const SizedBox(height: 8),
                            Text(
                              context.tr('MAU Community School'),
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            Text(user?.fullName ?? context.tr('Student')),
                          ],
                        ),
                      ),
                    ),
                    for (final item in const [
                      (Icons.menu_book_outlined, 'Subjects'),
                      (Icons.analytics_outlined, 'Analytics'),
                      (Icons.event_note_outlined, 'Study Plan'),
                      (Icons.person_outline, 'Profile'),
                      (Icons.workspace_premium_outlined, 'Results / ውጤቶች'),
                    ])
                      ListTile(
                        leading: Icon(item.$1),
                        title: Text(context.tr(item.$2)),
                        selected: _studentTabIndex ==
                            const [
                              'Subjects',
                              'Analytics',
                              'Study Plan',
                              'Profile',
                              'Results / ውጤቶች',
                            ].indexOf(item.$2),
                        onTap: () {
                          Navigator.pop(context);
                          setState(() => _studentTabIndex = const [
                                'Subjects',
                                'Analytics',
                                'Study Plan',
                                'Profile',
                                'Results / ውጤቶች',
                              ].indexOf(item.$2));
                        },
                      ),
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.logout),
                      title: Text(context.tr('Logout')),
                      onTap: _logout,
                    ),
                  ],
                ),
              ),
            )
          : null,
      bottomNavigationBar: DashboardChromeFooter(
        child: widget.role == UserRole.student
            ? NavigationBar(
                selectedIndex: _studentTabIndex,
                onDestinationSelected: (index) =>
                    setState(() => _studentTabIndex = index),
                destinations: [
                  NavigationDestination(
                    icon: Icon(Icons.menu_book_outlined),
                    label: context.tr('Subjects'),
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.analytics_outlined),
                    label: context.tr('Analytics'),
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.event_note_outlined),
                    label: context.tr('Study Plan'),
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    label: context.tr('Profile'),
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.workspace_premium_outlined),
                    label: context.tr('Results / ውጤቶች'),
                  ),
                ],
              )
            : widget.role == UserRole.teacher
                ? NavigationBar(
                    selectedIndex: _teacherTabIndex,
                    onDestinationSelected: (index) =>
                        setState(() => _teacherTabIndex = index),
                    destinations: [
                      NavigationDestination(
                        icon: Icon(Icons.dashboard_outlined),
                        label: context.tr('Dashboard'),
                      ),
                      NavigationDestination(
                        icon: Icon(Icons.person_outline),
                        label: context.tr('Profile'),
                      ),
                    ],
                  )
                : widget.role == UserRole.parent
                    ? NavigationBar(
                        selectedIndex: _parentTabIndex,
                        onDestinationSelected: (index) =>
                            setState(() => _parentTabIndex = index),
                        destinations: [
                          NavigationDestination(
                            icon: Icon(Icons.people_alt_outlined),
                            label: context.tr('Children'),
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.analytics_outlined),
                            label: context.tr('Progress'),
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.calendar_month_outlined),
                            label: context.tr('Study Plan'),
                          ),
                          NavigationDestination(
                            icon: Icon(Icons.person_outline),
                            label: context.tr('Profile'),
                          ),
                        ],
                      )
                    : null,
      ),
    );
  }

  bool _hasNoData(LearningProvider provider) =>
      provider.materials.isEmpty &&
      provider.questions.isEmpty &&
      provider.quizzes.isEmpty &&
      provider.pastExams.isEmpty &&
      provider.videos.isEmpty &&
      provider.attempts.isEmpty &&
      provider.parentDashboard == null &&
      provider.performance.isEmpty;

  Future<void> _refresh(LearningProvider provider) async {
    try {
      await provider.refresh();
      if (mounted) _message(context.tr('Learning data refreshed.'));
    } catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  Future<void> _syncStudentData(LearningProvider provider) async {
    try {
      await provider.refresh();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr('Learning progress synced.'))),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${context.tr('Could not sync learning progress:')} $error',
          ),
        ),
      );
    }
  }

  Future<void> _logout() async {
    if (widget.role == UserRole.teacher || widget.role == UserRole.parent) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(context.tr('Log out?')),
          content: Text(
            context.tr(
              'This will end your session and clear the active account from this device.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(context.tr('Logout')),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }
    final auth = context.read<AuthProvider>();
    try {
      await auth.logout();
    } on AuthFailure catch (failure) {
      if (mounted) _message(failure.message);
    } finally {
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
      }
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }
}

class _StudentLearningScreen extends StatefulWidget {
  const _StudentLearningScreen({
    required this.user,
    required this.provider,
    required this.selectedTab,
    required this.onSelectTab,
    required this.onLogout,
  });

  final AuthUserEntity? user;
  final LearningProvider provider;
  final int selectedTab;
  final ValueChanged<int> onSelectTab;
  final VoidCallback onLogout;

  @override
  State<_StudentLearningScreen> createState() => _StudentLearningScreenState();
}

class _StudentLearningScreenState extends State<_StudentLearningScreen> {
  String _subject = 'Mathematics';
  int _workspaceTab = 0;
  String _pastExamYear = 'All Years';
  bool _showSubjectWorkspace = false;
  Future<List<LearningMaterial>>? _studentBooksFuture;
  String _bookSearch = '';
  String _bookFilter = 'All';
  bool _offlineMode = false;
  String _analyticsFilter = 'All Assessments';
  String? _studyPlanFocusSubject;
  bool _showCompletedStudyPlans = false;

  @override
  void initState() {
    super.initState();
    _studentBooksFuture = _assignedGrade(widget.user) == null
        ? Future.value(const <LearningMaterial>[])
        : widget.provider.loadStudentBooks(_subject);
  }

  void _selectStudentSubject(String subject, LearningProvider provider) {
    setState(() {
      _subject = subject;
      _showSubjectWorkspace = true;
      _workspaceTab = 0;
      _pastExamYear = 'All Years';
      _bookSearch = '';
      _bookFilter = 'All';
      _studentBooksFuture = _assignedGrade(widget.user) == null
          ? Future.value(const <LearningMaterial>[])
          : provider.loadStudentBooks(subject);
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    final user = widget.user;
    final studentGrade = _assignedGrade(user);
    final gradeSection =
        studentGrade == null ? null : AppConstants.gradeLabel(studentGrade);
    if (widget.selectedTab == 1) {
      return _studentAnalytics(provider);
    }
    if (widget.selectedTab == 2) {
      return _studentStudyPlans(provider, studentGrade);
    }
    if (widget.selectedTab == 3) {
      return _studentProfile(user, studentGrade);
    }
    if (widget.selectedTab == 4) {
      return StudentRegionalResultsScreen(
        provider: provider,
        studentGrade: studentGrade,
        studentFullName: user?.fullName ?? '',
        studentUsername: user?.username ?? '',
        studentSchool: user?.school ?? '',
        studentGradeSection: user?.gradeSection ?? '',
      );
    }
    final studyPlans = provider.studyPlans
        .where((item) =>
            item.subject == _subject &&
            widget.user?.school == 'MAU Community School' &&
            studentGrade == 8 &&
            (item.grade == null || item.grade == 8))
        .toList()
      ..sort((left, right) => right.createdAt.compareTo(left.createdAt));

    if (_showSubjectWorkspace) {
      return _studentSubjectWorkspace(provider, studentGrade, gradeSection);
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title:
              '${context.tr('Welcome')}, ${user?.fullName ?? context.tr('Student')}',
          subtitle: '${context.tr(user?.school ?? 'MAU Community School')} • '
              '${context.tr(gradeSection ?? 'Grade not assigned')}',
          icon: Icons.school_rounded,
        ),
        if (studentGrade == 8) ...[
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              key: const ValueKey('student-results-destination'),
              leading: const Icon(Icons.workspace_premium_outlined),
              title: Text(context.tr('Results / ውጤቶች')),
              subtitle: Text(context.tr(
                'View published official Grade 8 Regional Exam results.',
              )),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => widget.onSelectTab(4),
            ),
          ),
        ],
        const SizedBox(height: 20),
        _SectionHeading(
          title: 'Your subjects',
          subtitle:
              'Choose a subject to explore its books, quizzes, exams, and videos.',
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 740 ? 3 : 2;
            final tileExtent = columns == 2 ? 160.0 : 132.0;
            final rowCount = (provider.subjects.length / columns).ceil();
            if (rowCount == 0) {
              return const _EmptyCard(
                message: 'No subjects are available for this student yet.',
              );
            }
            return SizedBox(
              height: rowCount * tileExtent + (rowCount - 1) * 12,
              child: GridView.builder(
                primary: false,
                itemCount: provider.subjects.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: tileExtent,
                ),
                itemBuilder: (context, index) {
                  final subject = provider.subjects[index];
                  final subjectAttempts = provider.attempts
                      .where((attempt) =>
                          studentGrade != null &&
                          attempt.grade == studentGrade &&
                          attempt.subject == subject)
                      .toList();
                  final count = provider.quizzes
                      .where((quiz) =>
                          canonicalSaamepSubject(quiz.subject) == subject &&
                          quiz.isPublished &&
                          studentGrade != null &&
                          quiz.grade == studentGrade)
                      .length;
                  final booksCount = provider.materials
                      .where((material) =>
                          canonicalSaamepSubject(material.subject) == subject &&
                          studentGrade != null &&
                          material.grade == 'Grade $studentGrade' &&
                          material.isPublished &&
                          material.videoUrl == null &&
                          material.type != 'Past Exam' &&
                          material.type != 'past_exam')
                      .length;
                  final videosCount = provider.videos
                      .where((video) =>
                          canonicalSaamepSubject(video.subject) == subject &&
                          studentGrade != null &&
                          video.grade == studentGrade)
                      .length;
                  final mastery = _averageScore(subjectAttempts, subject);
                  final hasAttempts = subjectAttempts.isNotEmpty;
                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _selectStudentSubject(subject, provider),
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              context.localizedSubject(subject),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              '$count ${context.tr('quizzes')} • '
                              '$booksCount ${context.tr('books')} • '
                              '$videosCount ${context.tr('videos')}'
                              '${hasAttempts ? ' • ${mastery.toStringAsFixed(0)}% ${context.tr('mastery')}' : ' • ${context.tr('Not assessed')}'}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        _SectionHeading(
          title: 'Study Plans',
          subtitle:
              'Complete each day and use the attached learning resources.',
        ),
        if (studyPlans.isEmpty)
          const _EmptyCard(
            message: 'No study plans have been assigned for this subject yet.',
          )
        else
          ...studyPlans.map(
            (studyPlan) => _StudentStudyPlanCard(
              plan: studyPlan,
              provider: provider,
              attempts: provider.attempts,
              onOpenMaterial: _openMaterial,
              onWatchVideo: _watchVideo,
              onOpenQuiz: (quiz) => _startManagedQuiz(provider, quiz),
              onReviewAttempt: (attempt) => _reviewAttempt(provider, attempt),
            ),
          ),
        const SizedBox(height: 20),
        if (provider.errorMessage != null) ...[
          const SizedBox(height: 8),
          _InlineError(message: provider.errorMessage!),
        ],
      ],
    );
  }

  Widget _studentSubjectWorkspace(
    LearningProvider provider,
    int? studentGrade,
    String? gradeSection,
  ) {
    final booksCount = provider.materials
        .where((material) =>
            material.subject == _subject &&
            material.videoUrl == null &&
            studentGrade != null &&
            material.grade == 'Grade $studentGrade' &&
            material.isPublished)
        .length;
    final quizzes = provider.quizzes
        .where((quiz) =>
            quiz.subject == _subject &&
            quiz.isPublished &&
            studentGrade != null &&
            quiz.grade == studentGrade)
        .toList(growable: false);
    final exams = provider.pastExams
        .where((exam) =>
            exam.subject == _subject &&
            exam.isPublished &&
            exam.grade == 8 &&
            saamepPastExamYears.contains(exam.examYear) &&
            studentGrade != null &&
            exam.grade == studentGrade)
        .toList(growable: false);
    final visibleExams = exams
        .where((exam) =>
            _pastExamYear == 'All Years' || exam.examYear == _pastExamYear)
        .toList(growable: false);
    final videos = provider.videos
        .where((video) =>
            video.subject == _subject &&
            studentGrade != null &&
            video.grade == studentGrade)
        .toList(growable: false);
    final recentAttempts = provider.attempts
        .where((attempt) =>
            attempt.subject == _subject &&
            (studentGrade == null || attempt.grade == studentGrade))
        .toList()
      ..sort((left, right) => right.completedAt.compareTo(left.completedAt));
    final extraPracticeQuestions = provider.questions
        .where((question) =>
            question.subject == _subject &&
            studentGrade != null &&
            question.grade == 'Grade $studentGrade')
        .toList(growable: false);
    final materialBooks = provider.materials
        .where((item) =>
            (item.type == 'Past Exam' || item.type == 'past_exam') &&
            item.subject == _subject &&
            studentGrade == 8 &&
            item.grade == 'Grade 8' &&
            saamepPastExamYears.contains(item.examYear ?? item.chapter))
        .toList(growable: false);
    final visibleMaterialBooks = materialBooks
        .where((paper) =>
            _pastExamYear == 'All Years' ||
            (paper.examYear ?? paper.chapter) == _pastExamYear)
        .toList(growable: false);
    final visibleExamCount = visibleExams.length + visibleMaterialBooks.length;
    final examCount = visibleExamCount;

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          key: const ValueKey('student-subject-workspace'),
          padding: const EdgeInsets.all(20),
          children: [
            TextButton.icon(
              key: const ValueKey('student-subject-back'),
              onPressed: () => setState(() => _showSubjectWorkspace = false),
              icon: const Icon(Icons.arrow_back),
              label: Text(context.tr('All subjects')),
              style: TextButton.styleFrom(alignment: Alignment.centerLeft),
            ),
            Card(
              color: const Color(0xFFEAF4EF),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CircleAvatar(
                          radius: 25,
                          backgroundColor: const Color(0xFF176B4D),
                          foregroundColor: Colors.white,
                          child: Icon(_subjectIcon(_subject)),
                        ),
                        Text(
                          context.localizedSubject(_subject),
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Chip(
                          avatar: const Icon(Icons.school_outlined, size: 18),
                          label: Text(
                            '${context.tr(gradeSection ?? 'Grade not assigned')} • '
                            '${context.tr('MAU Community School')}',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        SubjectSummaryPill(
                          key: const ValueKey('subject-summary-pill-0'),
                          icon: Icons.menu_book_outlined,
                          label: '$booksCount ${context.tr('Books')}',
                          selected: _workspaceTab == 0,
                          onTap: () => _selectWorkspaceTab(
                            provider,
                            studentGrade,
                            0,
                          ),
                        ),
                        SubjectSummaryPill(
                          key: const ValueKey('subject-summary-pill-1'),
                          icon: Icons.timer_outlined,
                          label: '${quizzes.length} ${context.tr('Quizzes')}',
                          selected: _workspaceTab == 1,
                          onTap: () => _selectWorkspaceTab(
                            provider,
                            studentGrade,
                            1,
                          ),
                        ),
                        SubjectSummaryPill(
                          key: const ValueKey('subject-summary-pill-2'),
                          icon: Icons.history_edu_outlined,
                          label: '${context.tr('Exams')} ($examCount)',
                          selected: _workspaceTab == 2,
                          onTap: () => _selectWorkspaceTab(
                            provider,
                            studentGrade,
                            2,
                          ),
                        ),
                        SubjectSummaryPill(
                          key: const ValueKey('subject-summary-pill-3'),
                          icon: Icons.ondemand_video_outlined,
                          label: '${videos.length} ${context.tr('Videos')}',
                          selected: _workspaceTab == 3,
                          onTap: () => _selectWorkspaceTab(
                            provider,
                            studentGrade,
                            3,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SegmentedButton<int>(
                segments: [
                  ButtonSegment(
                    value: 0,
                    label: Text('${context.tr('Books')} ($booksCount)'),
                  ),
                  ButtonSegment(
                    value: 1,
                    label: Text(
                      '${context.tr('Quizzes')} (${quizzes.length})',
                    ),
                  ),
                  ButtonSegment(
                    value: 2,
                    label: Text(
                      '${context.tr('Exams')} ($visibleExamCount)',
                    ),
                  ),
                  ButtonSegment(
                    value: 3,
                    label: Text('${context.tr('Videos')} (${videos.length})'),
                  ),
                ],
                selected: {_workspaceTab},
                onSelectionChanged: (selection) => _selectWorkspaceTab(
                  provider,
                  studentGrade,
                  selection.first,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Card(
              child: SwitchListTile(
                secondary: const Icon(Icons.cloud_off_outlined),
                title: Text(context.tr('Offline Mode')),
                subtitle: Text(
                  context.tr('Saved books are available without internet.'),
                ),
                value: _offlineMode,
                onChanged: (value) => setState(() => _offlineMode = value),
              ),
            ),
            if (_offlineMode)
              MaterialBanner(
                content: Text(
                  context.tr(
                    'Offline Mode is active. Unsaved books need an internet connection.',
                  ),
                ),
                leading: Icon(Icons.cloud_off_outlined),
                actions: [SizedBox.shrink()],
              ),
            if (studentGrade == null)
              const _EmptyCard(
                message:
                    'Your account needs a Grade 8 assignment to access learning materials.',
              )
            else if (_workspaceTab == 0)
              _buildStudentBooks(provider, studentGrade)
            else if (_workspaceTab == 1) ...[
              _SectionHeading(
                title: 'Published quizzes',
                subtitle: 'Timed practice for $_subject.',
              ),
              if (quizzes.isEmpty)
                const _EmptyCard(
                    message: 'No published quizzes are available yet.')
              else
                for (final quiz in quizzes)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(
                        child: Icon(Icons.timer_outlined),
                      ),
                      title: Text(quiz.title),
                      subtitle: Text(
                        '${quiz.chapter} • ${quiz.difficulty} • '
                        '${quiz.durationMinutes} min • ${quiz.questionCount} questions',
                      ),
                      trailing: FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(88, 44),
                        ),
                        onPressed: () => _startManagedQuiz(provider, quiz),
                        child: Text(context.tr('Start')),
                      ),
                    ),
                  ),
              if (extraPracticeQuestions.isNotEmpty)
                Card(
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.quiz_outlined),
                    ),
                    title: Text(context.tr('Additional chapter practice')),
                    subtitle: Text(
                      '${extraPracticeQuestions.length} questions • 3 minutes',
                    ),
                    trailing: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(88, 44),
                      ),
                      onPressed: () => _startQuiz(extraPracticeQuestions),
                      child: Text(context.tr('Start')),
                    ),
                  ),
                ),
              const SizedBox(height: 12),
              _recentAssessmentResults(provider, recentAttempts),
            ] else if (_workspaceTab == 2) ...[
              _SectionHeading(
                title: context.tr('Exams'),
                subtitle:
                    '${context.tr('Grade 8 Ministry Practice')} • ${context.localizedSubject(_subject)}',
              ),
              if (_assignedGrade(widget.user) == 8 &&
                  widget.user?.school == 'MAU Community School') ...[
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      key: const ValueKey('mock-exam-portal-open'),
                      onPressed: () => _openRegionalMockExamPortal(
                        provider,
                        initialTab: 0,
                      ),
                      icon: const Icon(Icons.schedule),
                      label: Text(context.tr('Mock Exam')),
                    ),
                    OutlinedButton.icon(
                      key: const ValueKey('regional-exam-portal-open'),
                      onPressed: () => _openRegionalMockExamPortal(
                        provider,
                        initialTab: 1,
                      ),
                      icon: const Icon(Icons.workspace_premium_outlined),
                      label: Text(context.tr('Regional Exam')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
              DropdownButtonFormField<String>(
                key: const ValueKey('student-exam-year-dropdown'),
                isExpanded: true,
                initialValue: _pastExamYear,
                decoration: InputDecoration(
                  labelText: context.tr('Exam Year'),
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.event_outlined),
                ),
                items: [
                  for (final year in ['All Years', ...saamepPastExamYears])
                    DropdownMenuItem(
                      value: year,
                      child: Text(
                        year == 'All Years'
                            ? context.tr(year)
                            : context.localizedExamYear(year),
                      ),
                    ),
                ],
                onChanged: (year) {
                  if (year != null) setState(() => _pastExamYear = year);
                },
              ),
              const SizedBox(height: 8),
              if (visibleExamCount == 0)
                _EmptyCard(
                  message: context.tr(
                    'No published Exams are available for this year.',
                  ),
                )
              else ...[
                for (final exam in visibleExams)
                  Builder(builder: (context) {
                    final attempts = provider.attempts
                        .where((attempt) => attempt.quizId == exam.id)
                        .toList();
                    return Card(
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.history_edu_outlined),
                        ),
                        title: Text(exam.title),
                        subtitle: Text(
                          '${context.localizedExamYear(exam.examYear ?? exam.chapter)} • ${context.tr('Grade 8 Ministry Practice')} • '
                          '${exam.durationMinutes} ${context.tr('min')} • ${exam.questionCount} ${context.tr('questions')} • '
                          '${attempts.isEmpty ? context.tr('Not attempted') : '${context.tr('Attempted')} ${attempts.length} ${context.tr(attempts.length == 1 ? 'time' : 'times')}'}',
                        ),
                        trailing: SizedBox(
                          width: 112,
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 8),
                            ),
                            onPressed: () => _startManagedQuiz(provider, exam),
                            child: Text(
                              context.tr(
                                attempts.isEmpty ? 'Start Exam' : 'Retake Exam',
                              ),
                              maxLines: 2,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                for (final paper in visibleMaterialBooks)
                  _MaterialTile(
                    material: paper,
                    onOpen: () => _openMaterial(paper),
                  ),
              ],
              const SizedBox(height: 12),
              _recentAssessmentResults(provider, recentAttempts),
            ] else ...[
              _SectionHeading(
                title: 'Video lessons',
                subtitle:
                    'Curated lessons for $_subject • Grade $studentGrade.',
              ),
              if (videos.isEmpty)
                const _EmptyCard(
                  message:
                      'No video lessons are available for this subject and grade.',
                )
              else
                for (final video in videos)
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Image.network(
                          video.thumbnailUrl,
                          height: 190,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox(
                            height: 120,
                            child: Center(
                              child: Icon(Icons.play_circle_outline, size: 40),
                            ),
                          ),
                        ),
                        ListTile(
                          title: Text(video.title),
                          subtitle: Text(
                            '${video.chapter} • ${_durationLabel(video.durationSeconds)}'
                            '${video.description?.isNotEmpty == true ? '\n${video.description}' : ''}',
                          ),
                          trailing: IconButton(
                            tooltip: context.tr('Watch lesson'),
                            onPressed: () => _watchVideo(video),
                            icon: const Icon(Icons.play_circle_fill),
                          ),
                        ),
                      ],
                    ),
                  ),
              if (provider.errorMessage?.toLowerCase().contains('offline') ==
                      true ||
                  provider.errorMessage?.toLowerCase().contains('network') ==
                      true)
                _EmptyCard(
                  message: context.tr(
                    'Internet Connection Required for Video Streaming.',
                  ),
                ),
            ],
            if (provider.errorMessage != null) ...[
              const SizedBox(height: 8),
              _InlineError(message: provider.errorMessage!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStudentBooks(LearningProvider provider, int studentGrade) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionHeading(
            title: 'Digital library',
            subtitle: 'Textbooks, recommended reading, and study notes.',
          ),
          TextField(
            key: const ValueKey('student-books-search'),
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: context.tr('Search books and notes'),
              border: OutlineInputBorder(),
            ),
            onChanged: (value) => setState(() => _bookSearch = value.trim()),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final filter in const [
                'All',
                'Textbooks',
                'Recommended',
                'Notes (PDF/Word)',
              ])
                FilterChip(
                  label: Text(context.tr(filter)),
                  selected: _bookFilter == filter,
                  onSelected: (_) => setState(() => _bookFilter = filter),
                ),
            ],
          ),
          FutureBuilder<List<LearningMaterial>>(
            future: _studentBooksFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              if (snapshot.hasError) {
                return _EmptyCard(
                  message:
                      '${context.tr('Could not load the digital library:')} '
                      '${snapshot.error}',
                );
              }
              final books = (snapshot.data ?? const <LearningMaterial>[])
                  .where((book) =>
                      book.videoUrl == null &&
                      book.isPublished &&
                      book.grade == 'Grade $studentGrade')
                  .where(_matchesStudentBookFilter)
                  .toList(growable: false);
              if (books.isEmpty) {
                return const _EmptyCard(
                  message: 'No books match your search and category filters.',
                );
              }
              return LayoutBuilder(
                builder: (context, constraints) {
                  final width = constraints.maxWidth >= 740
                      ? (constraints.maxWidth - 12) / 2
                      : constraints.maxWidth;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final book in books)
                        SizedBox(
                          width: width,
                          child: _StudentBookTile(
                            material: book,
                            onOpen: () => _openMaterial(book),
                            onDownload: () => _downloadBook(book),
                            onToggleOffline: () => _toggleBookOffline(book),
                            isOffline: () =>
                                widget.provider.isStudentBookOffline(book.id),
                          ),
                        ),
                    ],
                  );
                },
              );
            },
          ),
        ],
      );

  Widget _recentAssessmentResults(
    LearningProvider provider,
    List<QuizAttempt> attempts,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: 'Recent results',
          subtitle: 'Review your answers or ask Explain This about a mistake.',
        ),
        if (attempts.isEmpty)
          const _EmptyCard(
            message: 'Complete an assessment to see results here.',
          )
        else
          for (final attempt in attempts.take(5))
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            attempt.assessment,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                        ),
                        _ScoreBadge(score: attempt.percentage, threshold: 50),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${attempt.score}/${attempt.total} ${context.tr('correct')} • '
                      '${_dateLabel(attempt.completedAt)}',
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => _reviewAttempt(provider, attempt),
                        icon: const Icon(Icons.lightbulb_outline),
                        label: Text(context.tr('Review & Explain This')),
                      ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Future<void> _reviewAttempt(
    LearningProvider provider,
    QuizAttempt attempt,
  ) =>
      showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('${context.tr('Review')}: ${attempt.assessment}'),
          content: SizedBox(
            width: 620,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final item in attempt.review)
                    _MissedQuestionCard(
                      provider: provider,
                      attempt: attempt,
                      item: item,
                      offlineMode: _offlineMode,
                    ),
                  if (attempt.review.isEmpty)
                    Text(
                      context.tr(
                        'Detailed answer review is unavailable for this saved attempt.',
                      ),
                    ),
                  if (attempt.review.isNotEmpty &&
                      attempt.review.every(
                        (item) => item.answerIndex == item.correctIndex,
                      ))
                    Text(
                      context.tr('Excellent work — all answers are correct.'),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );

  Future<void> _downloadBook(LearningMaterial material) async {
    try {
      final fileFormat = material.fileFormat?.toLowerCase();
      final extension = fileFormat == 'docx' ? 'docx' : 'pdf';
      final fileName = material.fileName?.trim().isNotEmpty == true
          ? material.fileName!.trim()
          : '${material.title.replaceAll(RegExp(r'[<>:"/\\\\|?*]'), '_')}.$extension';
      String? location;
      if (material.fileUrl?.trim().isNotEmpty == true) {
        location = await downloadFileUrl(
          url: material.fileUrl!,
          fileName: fileName,
        );
      } else {
        final bytes = material.filePath?.isNotEmpty == true
            ? await widget.provider.loadPdfBytes(material)
            : createStructuredBookPdf(material);
        location = await saveDownloadedBytes(
          fileName: fileName,
          bytes: bytes,
          contentType: material.mimeType ?? 'application/pdf',
        );
      }
      if (!mounted) return;
      _message(location == 'browser-download'
          ? 'Download started: $fileName'
          : 'Downloaded to ${location ?? fileName}');
    } catch (error) {
      if (mounted)
        _message('Could not download this book: ${_errorText(error)}');
    }
  }

  void _selectWorkspaceTab(
    LearningProvider provider,
    int? studentGrade,
    int tab,
  ) {
    setState(() {
      _workspaceTab = tab;
      if (tab == 0 && studentGrade != null) {
        _studentBooksFuture = provider.loadStudentBooks(_subject);
      }
    });
  }

  IconData _subjectIcon(String subject) => switch (subject) {
        'Mathematics' => Icons.functions,
        'English' => Icons.translate,
        'General Science' => Icons.science_outlined,
        'ሕብረተሰብ' => Icons.public,
        'Citizenship' => Icons.gavel_outlined,
        'አማርኛ' => Icons.menu_book_outlined,
        _ => Icons.school_outlined,
      };

  String _durationLabel(int? seconds) {
    if (seconds == null || seconds <= 0) return context.tr('Video lesson');
    final minutes = seconds ~/ 60;
    final remainingSeconds = seconds % 60;
    return remainingSeconds == 0
        ? '$minutes ${context.tr('min')}'
        : '$minutes:${remainingSeconds.toString().padLeft(2, '0')} '
            '${context.tr('min')}';
  }

  Future<void> _watchVideo(LearningVideo video) async {
    if (_offlineMode) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.tr('Internet Connection Required for Video Streaming.'),
          ),
        ),
      );
      return;
    }
    await showYoutubeVideoPlayer(
      context,
      videoUrl: video.videoUrl,
      title: video.title,
    );
  }

  int? _assignedGrade(AuthUserEntity? user) {
    final gradeSection = user?.gradeSection?.trim() ?? '';
    final match = RegExp(
      r'\b(?:grade|year)\s*8\b',
      caseSensitive: false,
    ).firstMatch(gradeSection);
    return match == null ? null : 8;
  }

  Widget _studentAnalytics(LearningProvider provider) {
    if (_assignedGrade(widget.user) != 8 ||
        widget.user?.school != 'MAU Community School') {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            context.tr(
              'Student analytics are available only for Grade 8 at MAU Community School.',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final grade8Attempts = provider.attempts
        .where((attempt) =>
            (attempt.grade == null || attempt.grade == 8) &&
            provider.subjects.contains(attempt.subject))
        .toList()
      ..sort((left, right) => right.completedAt.compareTo(left.completedAt));
    final attempts = grade8Attempts.where((attempt) {
      if (_analyticsFilter == 'Chapter Quizzes') {
        return attempt.examType != 'PAST_EXAM';
      }
      if (_analyticsFilter == 'Exams') {
        return attempt.examType == 'PAST_EXAM';
      }
      return true;
    }).toList(growable: false);
    final average = _meanScore(attempts.map((item) => item.percentage));
    final ministryReadiness = _meanScore(
      grade8Attempts
          .where((item) => item.examType == 'PAST_EXAM')
          .map((item) => item.percentage),
    );
    final excellent = attempts.where((item) => item.percentage >= 80).length;
    final good = attempts
        .where((item) => item.percentage >= 50 && item.percentage < 80)
        .length;
    final atRisk = attempts.where((item) => item.percentage < 50).length;
    final chapterCorrect = <String, int>{};
    final chapterQuestions = <String, int>{};
    for (final attempt in attempts) {
      for (final item in attempt.review) {
        final key = '${item.subject}\u0000${item.chapter}';
        chapterQuestions.update(key, (value) => value + 1, ifAbsent: () => 1);
        if (item.answerIndex == item.correctIndex) {
          chapterCorrect.update(key, (value) => value + 1, ifAbsent: () => 1);
        }
      }
      if (attempt.review.isEmpty &&
          attempt.chapter?.trim().isNotEmpty == true &&
          attempt.total > 0) {
        final key = '${attempt.subject}\u0000${attempt.chapter}';
        chapterCorrect.update(
          key,
          (value) => value + attempt.score,
          ifAbsent: () => attempt.score,
        );
        chapterQuestions.update(
          key,
          (value) => value + attempt.total,
          ifAbsent: () => attempt.total,
        );
      }
    }
    final subjectScores = [
      for (final subject in provider.subjects)
        _AnalyticsScore(
          label: subject,
          score: _averageScore(attempts, subject),
          attempts: attempts.where((item) => item.subject == subject).length,
        ),
    ];
    final chapterScores = chapterQuestions.entries.map((entry) {
      final separator = entry.key.indexOf('\u0000');
      final subject = entry.key.substring(0, separator);
      final chapter = entry.key.substring(separator + 1);
      return _AnalyticsScore(
        label: chapter,
        subject: subject,
        score: 100 * chapterCorrect[entry.key]! / entry.value,
        attempts: entry.value,
      );
    }).toList()
      ..sort((left, right) => left.score.compareTo(right.score));
    return Center(
      child: ConstrainedBox(
        key: const ValueKey('student-analytics-content'),
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  context.tr('Academic Performance & Analytics'),
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                Chip(
                  avatar: Icon(Icons.school_outlined, size: 18),
                  label: Text(context.tr('Grade 8 • MAU Community School')),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final filter in const [
                  'All Assessments',
                  'Chapter Quizzes',
                  'Exams',
                ])
                  ChoiceChip(
                    label: Text(context.tr(filter)),
                    selected: _analyticsFilter == filter,
                    onSelected: (_) =>
                        setState(() => _analyticsFilter = filter),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            _analyticsGrid(
              context,
              [
                _ReadinessMetricCard(
                  score: ministryReadiness,
                  attempts: grade8Attempts
                      .where((item) => item.examType == 'PAST_EXAM')
                      .length,
                ),
                _StudentMetricCard(
                  label: context.tr('Overall Average Score'),
                  value: '${average.toStringAsFixed(1)}%',
                  icon: Icons.insights_outlined,
                ),
                _StudentMetricCard(
                  label: context.tr('Assessments Completed'),
                  value: '${attempts.length}',
                  icon: Icons.fact_check_outlined,
                ),
                _StudentMetricCard(
                  label: context.tr('Mastery Breakdown'),
                  value: '$excellent ${context.tr('Excellent')} • '
                      '$good ${context.tr('Good')} • '
                      '$atRisk ${context.tr('At-Risk')}',
                  icon: Icons.donut_small_outlined,
                ),
              ],
              desktopColumns: 4,
            ),
            const SizedBox(height: 18),
            _analyticsGrid(
              context,
              [
                _AnalyticsChartCard(
                  title: context.tr('Subject Performance'),
                  child: Column(
                    children: [
                      for (final subject in subjectScores)
                        _AnalyticsBar(score: subject),
                    ],
                  ),
                ),
                _AnalyticsChartCard(
                  title: context.tr('Mastery Breakdown & Score Trend'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _MasteryDistribution(
                        excellent: excellent,
                        good: good,
                        atRisk: atRisk,
                      ),
                      const SizedBox(height: 12),
                      _ScoreTrend(
                        values: attempts
                            .take(8)
                            .toList()
                            .reversed
                            .map((item) => item.percentage.toDouble())
                            .toList(),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            const _SectionHeading(
              title: 'Color-Coded Subject & Chapter Mastery Map',
              subtitle:
                  'Expand a subject to see chapter results from completed assessments.',
            ),
            for (final subject in provider.subjects)
              _SubjectMasteryTile(
                subject: subject,
                score: _averageScore(attempts, subject),
                attemptCount:
                    attempts.where((item) => item.subject == subject).length,
                chapters: chapterScores
                    .where((chapter) => chapter.subject == subject)
                    .toList(),
              ),
            const SizedBox(height: 12),
            const _SectionHeading(
              title: 'Actionable Recent Results',
              subtitle:
                  'Review answers and open remediation plans for at-risk results.',
            ),
            if (attempts.isEmpty)
              const _EmptyCard(
                message: 'Your completed assessments will appear here.',
              )
            else
              for (final attempt in attempts.take(10))
                _AnalyticsAttemptCard(
                  attempt: attempt,
                  onReview: () => _reviewAttempt(provider, attempt),
                  onStudyPlan: attempt.percentage < 50
                      ? () {
                          _studyPlanFocusSubject = attempt.subject;
                          widget.onSelectTab(2);
                        }
                      : null,
                ),
          ],
        ),
      ),
    );
  }

  Widget _analyticsGrid(
    BuildContext context,
    List<Widget> children, {
    int desktopColumns = 2,
  }) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 900
              ? desktopColumns
              : constraints.maxWidth >= 600
                  ? 2
                  : 1;
          final itemWidth =
              (constraints.maxWidth - 12 * (columns - 1)) / columns;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final child in children)
                SizedBox(width: itemWidth, child: child),
            ],
          );
        },
      );

  Widget _studentStudyPlans(LearningProvider provider, int? studentGrade) {
    final plans = provider.studyPlans
        .where((plan) =>
            widget.user?.school == 'MAU Community School' &&
            studentGrade == 8 &&
            (plan.grade == null || plan.grade == 8))
        .toList()
      ..sort((left, right) {
        final leftFocused = left.subject == _studyPlanFocusSubject;
        final rightFocused = right.subject == _studyPlanFocusSubject;
        if (leftFocused != rightFocused) return leftFocused ? -1 : 1;
        return right.createdAt.compareTo(left.createdAt);
      });
    final activePlans = plans.where((plan) => !plan.isCompleted).toList();
    final completedPlans = plans.where((plan) => plan.isCompleted).toList();
    final visiblePlans =
        _showCompletedStudyPlans ? completedPlans : activePlans;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const _SectionHeading(
              title: 'Adaptive Study Plan',
              subtitle:
                  'Follow the day-by-day roadmap, review weak chapters, and retake to reach 50%.',
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: const Icon(Icons.school_outlined, size: 18),
                label: const Text('Grade 8 • MAU Community School'),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text('Active Plans (${activePlans.length})'),
                  selected: !_showCompletedStudyPlans,
                  onSelected: (_) =>
                      setState(() => _showCompletedStudyPlans = false),
                ),
                ChoiceChip(
                  label: Text('Completed (${completedPlans.length})'),
                  selected: _showCompletedStudyPlans,
                  onSelected: (_) =>
                      setState(() => _showCompletedStudyPlans = true),
                ),
              ],
            ),
            if (_studyPlanFocusSubject != null)
              _InlineError(
                message:
                    'Showing the remediation plan for $_studyPlanFocusSubject first.',
              ),
            if (visiblePlans.isEmpty)
              _EmptyCard(
                message: _showCompletedStudyPlans
                    ? 'Completed study plans will appear here.'
                    : 'Teacher-assigned or remedial study plans will appear here.',
              )
            else
              for (final plan in visiblePlans)
                _StudentStudyPlanCard(
                  plan: plan,
                  provider: provider,
                  attempts: provider.attempts,
                  onOpenMaterial: _openMaterial,
                  onWatchVideo: _watchVideo,
                  onOpenQuiz: (quiz) => _startManagedQuiz(provider, quiz),
                  onReviewAttempt: (attempt) =>
                      _reviewAttempt(provider, attempt),
                ),
          ],
        ),
      ),
    );
  }

  Widget _studentProfile(AuthUserEntity? user, int? studentGrade) {
    final appearance = context.watch<AppearanceProvider>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const _SectionHeading(
          title: 'Student Profile',
          subtitle: 'Account details and shared-device preferences.',
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(context.tr('Name')),
                subtitle: Text(user?.fullName ?? context.tr('Student')),
                trailing: IconButton(
                  tooltip: context.tr('Edit name'),
                  onPressed: _editStudentName,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.alternate_email),
                title: Text(context.tr('Username')),
                subtitle: Text(user?.username ?? '—'),
              ),
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: Text(context.tr('School')),
                subtitle: Text(
                  user?.school ?? context.tr('MAU Community School'),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.class_outlined),
                title: Text(context.tr('Grade')),
                subtitle: Text(
                  user?.gradeSection ??
                      (studentGrade == null
                          ? context.tr('Not assigned')
                          : 'Grade $studentGrade'),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.person_search_outlined),
                title: Text(context.tr('Gender')),
                subtitle: Text(user?.gender ?? context.tr('Not provided')),
              ),
              ListTile(
                leading: Icon(Icons.verified_user_outlined),
                title: Text(context.tr('Role and status')),
                subtitle: Text(context.tr('Student · Active (read-only)')),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.help_outline),
                title: Text(context.tr('Security question')),
                subtitle: Text(
                  user?.securityQuestion ?? context.tr('Recovery question set'),
                ),
                trailing: IconButton(
                  tooltip: context.tr('Edit security question'),
                  onPressed: _editStudentSecurityQuestion,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.password_outlined),
                title: Text(context.tr('Change password')),
                subtitle: Text(
                  context.tr('Verify your current password first.'),
                ),
                trailing: IconButton(
                  tooltip: context.tr('Change password'),
                  onPressed: _changeStudentPassword,
                  icon: const Icon(Icons.chevron_right),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: Text(context.tr('Dark Mode (Night Mode)')),
                value: appearance.darkMode,
                onChanged: (value) => appearance.setDarkMode(value),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.contrast_outlined),
                title: Text(context.tr('High Contrast')),
                value: appearance.highContrast,
                onChanged: (value) => appearance.setHighContrast(value),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: widget.onLogout,
          icon: const Icon(Icons.logout),
          label: Text(context.tr('Logout')),
        ),
      ],
    );
  }

  Future<void> _editStudentName() async {
    final controller = TextEditingController(
      text: widget.user?.fullName ?? '',
    );
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Edit name')),
        content: TextField(
          controller: controller,
          maxLength: 120,
          decoration: InputDecoration(labelText: context.tr('Full name')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(context.tr('Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || !mounted) return;
    final success =
        await context.read<AuthProvider>().updateStudentProfile(fullName: name);
    if (mounted) {
      _message(success
          ? context.tr('Profile updated.')
          : context.read<AuthProvider>().errorMessage ??
              context.tr('Profile update failed.'));
    }
  }

  Future<void> _editStudentSecurityQuestion() async {
    var question = AuthProvider.securityQuestions.first;
    final answerController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(context.tr('Update security question')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                value: question,
                items: AuthProvider.securityQuestions
                    .map((item) =>
                        DropdownMenuItem(value: item, child: Text(item)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => question = value);
                  }
                },
              ),
              TextField(
                controller: answerController,
                decoration: InputDecoration(
                  labelText: context.tr('Answer'),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(context.tr('Save')),
            ),
          ],
        ),
      ),
    );
    final answer = answerController.text;
    answerController.dispose();
    if (submitted != true || !mounted) return;
    final auth = context.read<AuthProvider>();
    final success = await auth.updateStudentSecurityQuestion(
      securityQuestion: question,
      securityAnswer: answer,
    );
    if (mounted) {
      _message(success
          ? context.tr('Security question updated.')
          : auth.errorMessage ??
              context.tr('Security question update failed.'));
    }
  }

  Future<void> _changeStudentPassword() async {
    final currentController = TextEditingController();
    final nextController = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Change password')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.tr('Current password'),
              ),
            ),
            TextField(
              controller: nextController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: context.tr('New password (12+ characters)'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.tr('Update')),
          ),
        ],
      ),
    );
    final currentPassword = currentController.text;
    final newPassword = nextController.text;
    currentController.dispose();
    nextController.dispose();
    if (submitted != true || !mounted) return;
    final auth = context.read<AuthProvider>();
    final success = await auth.changeStudentPassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    if (mounted) {
      _message(success
          ? 'Password updated.'
          : auth.errorMessage ?? 'Password update failed.');
    }
  }

  bool _matchesStudentBookFilter(LearningMaterial material) {
    final title = material.title.toLowerCase();
    final queryMatches = _bookSearch.isEmpty ||
        title.contains(_bookSearch.toLowerCase()) ||
        material.chapter.toLowerCase().contains(_bookSearch.toLowerCase()) ||
        (material.authorOrSource?.toLowerCase().contains(
                  _bookSearch.toLowerCase(),
                ) ??
            false);
    final type = material.materialType ??
        (material.type == 'Textbook'
            ? 'textbook'
            : material.type == 'Reference Book'
                ? 'recommendation'
                : material.type == 'PDF Notes'
                    ? 'pdf_note'
                    : '');
    final categoryMatches = switch (_bookFilter) {
      'Textbooks' => type == 'textbook',
      'Recommended' => type == 'recommendation',
      'Notes (PDF/Word)' => type == 'pdf_note' || type == 'word_note',
      _ => true,
    };
    return queryMatches && categoryMatches;
  }

  Future<void> _toggleBookOffline(LearningMaterial material) async {
    try {
      if (await widget.provider.isStudentBookOffline(material.id)) {
        await widget.provider.removeStudentBookOffline(material.id);
        if (mounted) _message(context.tr('Removed from Offline storage.'));
      } else {
        final fullBook = await widget.provider.loadStudentBook(material.id);
        await widget.provider.saveStudentBookOffline(fullBook);
        if (mounted) _message(context.tr('Saved Offline.'));
      }
    } catch (error) {
      if (mounted)
        _message('Could not update Offline storage: ${_errorText(error)}');
    }
  }

  Future<void> _openMaterial(LearningMaterial material) async {
    try {
      if (material.videoUrl != null) {
        final opened = await openExternalUrl(material.videoUrl!);
        if (!opened && mounted) _message('Could not open the video link.');
        return;
      }
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => StudentBookReaderScreen(
            initialMaterial: material,
            loadBook: widget.provider.loadStudentBook,
            isOffline: widget.provider.isStudentBookOffline,
            saveOffline: widget.provider.saveStudentBookOffline,
            removeOffline: widget.provider.removeStudentBookOffline,
            saveProgress: (id, index, percent) =>
                widget.provider.updateStudentBookProgress(
              materialId: id,
              lastChapterIndex: index,
              progressPercent: percent,
            ),
            offlineMode: _offlineMode,
            openFileUrl: openExternalUrl,
            openAttachment: (book) async {
              if (book.fileUrl != null) {
                return openExternalUrl(book.fileUrl!);
              }
              if (book.filePath != null) {
                final url = await widget.provider.createPdfDownloadUrl(book.id);
                return openExternalUrl(url);
              }
              return false;
            },
          ),
        ),
      );
      if (mounted) {
        setState(() {
          _studentBooksFuture = widget.provider.loadStudentBooks(_subject);
        });
      }
    } catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  Future<void> _startQuiz(List<LearningQuestion> questions) async {
    final result = await showDialog<LearningResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _TimedQuizDialog(
        provider: widget.provider,
        subject: _subject,
        questions: questions,
      ),
    );
    if (!mounted || result == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => _QuizReviewDialog(
        provider: widget.provider,
        result: result,
        offlineMode: _offlineMode,
      ),
    );
  }

  Future<void> _startManagedQuiz(
    LearningProvider provider,
    LearningQuiz quiz,
  ) async {
    try {
      final questions = await provider.loadLearningQuizQuestions(quiz.id);
      if (!mounted) return;
      if (questions.isEmpty) {
        _message('This quiz has no questions available.');
        return;
      }
      final result = await showDialog<LearningQuizResult>(
        context: context,
        barrierDismissible: false,
        builder: (context) => _ManagedTimedQuizDialog(
          provider: provider,
          quiz: quiz,
          questions: questions,
        ),
      );
      if (!mounted || result == null) return;
      await showDialog<void>(
        context: context,
        builder: (context) => _ManagedQuizReviewDialog(
          provider: provider,
          quiz: quiz,
          result: result,
          offlineMode: _offlineMode,
          onOpenStudyPlan: () => widget.onSelectTab(2),
        ),
      );
    } catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  Future<void> _openRegionalMockExamPortal(
    LearningProvider provider, {
    required int initialTab,
  }) async {
    final student = widget.user;
    if (student == null ||
        _assignedGrade(student) != 8 ||
        student.school != 'MAU Community School') {
      _message('This exam portal is available only to MAU Grade 8 students.');
      return;
    }

    try {
      final papers = await Future.wait([
        provider.loadStudentExams(examMode: 'mock_exam'),
        provider.loadStudentExams(examMode: 'regional_exam'),
      ]);
      if (!mounted) return;
      await Navigator.of(context, rootNavigator: true).push<void>(
        MaterialPageRoute(
          builder: (_) => RegionalMockExamPortal(
            student: student,
            schoolStudentId: student.id,
            gradeSection: student.gradeSection ?? 'Grade 8',
            papers: [...papers[0], ...papers[1]],
            initialTab: initialTab,
            demoMode: student.isOfflineSession,
            onUnlock: (paper, {pin, required ethicsCertified}) =>
                provider.unlockStudentExam(
              paper.id,
              pin: pin,
              ethicsCertified: ethicsCertified,
            ),
            onStartExam: (paper, session) =>
                _startPortalExam(provider, paper, session),
          ),
        ),
      );
    } catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  Future<void> _startPortalExam(
    LearningProvider provider,
    StudentExamPaper paper,
    StudentExamSession session,
  ) async {
    final quiz = LearningQuiz(
      id: paper.id,
      subject: paper.isComprehensive ? 'All Subjects' : paper.subject,
      grade: 8,
      title: paper.title,
      chapter: 'Regional examination',
      durationMinutes: paper.durationMinutes,
      isPublished: true,
      createdAt: DateTime.now(),
      examType:
          paper.examMode == 'regional_exam' ? 'PAST_EXAM' : 'CHAPTER_QUIZ',
      examYear: paper.examYear,
      examMode: paper.examMode,
      isComprehensive: paper.isComprehensive,
      questionCount: paper.questionCount,
    );
    try {
      final result =
          await Navigator.of(context, rootNavigator: true).push<Object>(
        MaterialPageRoute(
          builder: (_) => _PortalTimedExam(
            provider: provider,
            quiz: quiz,
            session: session,
          ),
        ),
      );
      if (!mounted || result == null) return;
      if (paper.examMode == 'regional_exam') {
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => SealedRegionalExamReceipt(
            onReturn: () {
              Navigator.pop(dialogContext);
              Navigator.of(context, rootNavigator: true).pop();
            },
          ),
        );
        return;
      }
      if (result is! LearningQuizResult) return;
      await showDialog<void>(
        context: context,
        builder: (context) => _ManagedQuizReviewDialog(
          provider: provider,
          quiz: quiz,
          result: result,
          offlineMode: _offlineMode,
          onOpenStudyPlan: () => widget.onSelectTab(2),
        ),
      );
    } catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _TimedQuizDialog extends StatelessWidget {
  const _TimedQuizDialog({
    required this.provider,
    required this.subject,
    required this.questions,
  });

  final LearningProvider provider;
  final String subject;
  final List<LearningQuestion> questions;

  @override
  Widget build(BuildContext context) => ExamTakingScreen<LearningResult>(
        title: '$subject practice',
        durationMinutes: 3,
        questions: [
          for (final question in questions)
            ExamQuestionDisplay(
              prompt: question.prompt,
              options: question.options,
            ),
        ],
        onSubmit: (answers) => provider.submitQuiz(
          QuizSubmission(
            subject: subject,
            assessment: 'Ministry Exam practice',
            answers: [
              for (var index = 0; index < questions.length; index++)
                QuizAnswer(
                  questionId: questions[index].id,
                  answerIndex: answers[index],
                ),
            ],
          ),
        ),
      );
}

class _QuizReviewDialog extends StatelessWidget {
  const _QuizReviewDialog({
    required this.provider,
    required this.result,
    required this.offlineMode,
  });

  final LearningProvider provider;
  final LearningResult result;
  final bool offlineMode;

  @override
  Widget build(BuildContext context) {
    final attempt = result.attempt;
    return AlertDialog(
      title: Text('Practice complete: ${attempt.percentage}%'),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${attempt.score} of ${attempt.total} answers correct.'),
              if (attempt.id.startsWith('offline-')) ...[
                const SizedBox(height: 8),
                const Text(
                  'This result was saved on this device in offline mode.',
                ),
              ],
              const SizedBox(height: 12),
              for (final item in attempt.review)
                _MissedQuestionCard(
                  provider: provider,
                  attempt: attempt,
                  item: item,
                  offlineMode: offlineMode,
                ),
              if (result.studyPlan != null) ...[
                const SizedBox(height: 12),
                _StudyPlanCard(plan: result.studyPlan),
              ],
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Continue studying'),
        ),
      ],
    );
  }
}

class _MissedQuestionCard extends StatelessWidget {
  const _MissedQuestionCard({
    required this.provider,
    required this.attempt,
    required this.item,
    required this.offlineMode,
  });

  final LearningProvider provider;
  final QuizAttempt attempt;
  final QuizReviewItem item;
  final bool offlineMode;

  @override
  Widget build(BuildContext context) {
    final item = this.item;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.prompt,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text('Your answer: ${_option(item, item.answerIndex)}'),
            Text('Correct answer: ${_option(item, item.correctIndex)}'),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => _explain(context),
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Explain This'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _explain(BuildContext context) => showDialog<void>(
        context: context,
        builder: (context) => _StepByStepExplanationDialog(
          provider: provider,
          questionId: item.questionId,
          attemptId: attempt.id,
          questionText: item.prompt,
          yourAnswer: _option(item, item.answerIndex),
          correctAnswer: _option(item, item.correctIndex),
          studentChoice: item.answerIndex < 0 ? '' : 'ABCD'[item.answerIndex],
          isCorrect: item.answerIndex == item.correctIndex,
          offlineMode: offlineMode,
        ),
      );

  String _option(QuizReviewItem item, int index) =>
      index < 0 ? 'Not answered' : item.options[index];
}

class _ManagedTimedQuizDialog extends StatelessWidget {
  const _ManagedTimedQuizDialog({
    required this.provider,
    required this.quiz,
    required this.questions,
  });

  final LearningProvider provider;
  final LearningQuiz quiz;
  final List<LearningQuizQuestion> questions;

  @override
  Widget build(BuildContext context) => ExamTakingScreen<LearningQuizResult>(
        title: quiz.title,
        durationMinutes: quiz.durationMinutes,
        questions: [
          for (final question in questions)
            ExamQuestionDisplay(
              prompt: question.prompt,
              options: question.options,
            ),
        ],
        onSubmit: (answers) => provider.submitLearningQuiz(
          quiz.id,
          [
            for (var index = 0; index < questions.length; index++)
              LearningQuizAnswer(
                questionId: questions[index].id,
                answerIndex: answers[index] < 0 ? null : answers[index],
              ),
          ],
        ),
      );
}

class _PortalTimedExam extends StatelessWidget {
  const _PortalTimedExam({
    required this.provider,
    required this.quiz,
    required this.session,
  });

  final LearningProvider provider;
  final LearningQuiz quiz;
  final StudentExamSession session;

  @override
  Widget build(BuildContext context) => ExamTakingScreen<Object>(
        title: quiz.title,
        durationMinutes: quiz.durationMinutes,
        fullScreen: true,
        questions: [
          for (final question in session.questions)
            ExamQuestionDisplay(
              prompt: question.prompt,
              options: question.options,
            ),
        ],
        onSubmit: (answers) async {
          final mapped = [
            for (var index = 0; index < session.questions.length; index++)
              LearningQuizAnswer(
                questionId: session.questions[index].id,
                answerIndex: answers[index] < 0 ? null : answers[index],
              ),
          ];
          if (quiz.examMode == 'regional_exam') {
            await provider.submitRegionalExam(
              quiz.id,
              session.sessionToken,
              mapped,
            );
            return const _RegionalExamSealedSubmission();
          }
          return provider.submitStudentExam(
            quiz.id,
            session.sessionToken,
            mapped,
          );
        },
      );
}

class _RegionalExamSealedSubmission {
  const _RegionalExamSealedSubmission();
}

class _ManagedQuizReviewDialog extends StatelessWidget {
  const _ManagedQuizReviewDialog({
    required this.provider,
    required this.quiz,
    required this.result,
    required this.offlineMode,
    required this.onOpenStudyPlan,
  });

  final LearningProvider provider;
  final LearningQuiz quiz;
  final LearningQuizResult result;
  final bool offlineMode;
  final VoidCallback onOpenStudyPlan;

  @override
  Widget build(BuildContext context) {
    final isAtRisk = result.percentage < 50;
    final status = isAtRisk
        ? 'At-Risk (< 50%)'
        : result.percentage >= 80
            ? 'Excellent'
            : 'Good';
    final statusColor = isAtRisk
        ? const Color(0xFF991B1B)
        : result.percentage >= 80
            ? const Color(0xFF166534)
            : const Color(0xFFD97706);
    final statusBackground = isAtRisk
        ? const Color(0xFFFEE2E2)
        : result.percentage >= 80
            ? const Color(0xFFDCFCE7)
            : const Color(0xFFFEF3C7);
    return AlertDialog(
      title: Text('${quiz.title}: ${result.percentage.toStringAsFixed(0)}%'),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Score: ${result.score}/${result.total} '
                '(${result.percentage.toStringAsFixed(0)}%).',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Chip(
                avatar: Icon(
                  isAtRisk
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline,
                  color: statusColor,
                ),
                label: Text(
                  status,
                  style: TextStyle(
                    color: statusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                backgroundColor: statusBackground,
              ),
              if (result.isOffline) ...[
                const SizedBox(height: 8),
                const Text(
                  'This result was saved on this device in offline mode.',
                ),
              ],
              if (isAtRisk) ...[
                const SizedBox(height: 10),
                const _InlineError(
                  message:
                      'At-Risk: this score is below 50%. Follow your Study Plan.',
                ),
              ],
              const SizedBox(height: 12),
              for (final item in result.review)
                _ManagedQuizReviewQuestion(
                  provider: provider,
                  result: result,
                  item: item,
                  offlineMode: offlineMode,
                ),
              if (result.studyPlan != null)
                _StudyPlanCard(plan: result.studyPlan!),
            ],
          ),
        ),
      ),
      actions: [
        if (result.percentage < 50)
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              onOpenStudyPlan();
            },
            child: const Text('Open Study Plan'),
          ),
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Continue studying'),
        ),
      ],
    );
  }
}

class _ManagedQuizReviewQuestion extends StatefulWidget {
  const _ManagedQuizReviewQuestion({
    required this.provider,
    required this.result,
    required this.item,
    required this.offlineMode,
  });

  final LearningProvider provider;
  final LearningQuizResult result;
  final LearningQuizReviewItem item;
  final bool offlineMode;

  @override
  State<_ManagedQuizReviewQuestion> createState() =>
      _ManagedQuizReviewQuestionState();
}

class _ManagedQuizReviewQuestionState
    extends State<_ManagedQuizReviewQuestion> {
  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(item.prompt,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 5),
            Text('Your answer: ${_option(item, item.answerIndex)}'),
            Text('Correct answer: ${_option(item, item.correctIndex)}'),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _explain,
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Explain This'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _option(LearningQuizReviewItem item, int? index) =>
      index == null || index < 0 ? 'Not answered' : item.options[index];

  Future<void> _explain() async {
    await showDialog<void>(
      context: context,
      builder: (context) => _StepByStepExplanationDialog(
        provider: widget.provider,
        questionId: widget.item.questionId,
        resultId: widget.result.id,
        questionText: widget.item.prompt,
        yourAnswer: _option(widget.item, widget.item.answerIndex),
        correctAnswer: _option(widget.item, widget.item.correctIndex),
        studentChoice: widget.item.answerIndex == null
            ? ''
            : 'ABCD'[widget.item.answerIndex!],
        isCorrect: widget.item.answerIndex == widget.item.correctIndex,
        offlineMode: widget.offlineMode,
      ),
    );
  }
}

class _StepByStepExplanationDialog extends StatefulWidget {
  const _StepByStepExplanationDialog({
    required this.provider,
    required this.questionId,
    this.resultId,
    this.attemptId,
    required this.questionText,
    required this.yourAnswer,
    required this.correctAnswer,
    required this.studentChoice,
    required this.isCorrect,
    required this.offlineMode,
  });

  final LearningProvider provider;
  final String questionId;
  final String? resultId;
  final String? attemptId;
  final String questionText;
  final String yourAnswer;
  final String correctAnswer;
  final String studentChoice;
  final bool isCorrect;
  final bool offlineMode;

  @override
  State<_StepByStepExplanationDialog> createState() =>
      _StepByStepExplanationDialogState();
}

class _StepByStepExplanationDialogState
    extends State<_StepByStepExplanationDialog> {
  ExplanationResult? _result;
  String? _errorMessage;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadExplanation();
  }

  Future<void> _loadExplanation() async {
    setState(() {
      _loading = true;
      _errorMessage = null;
    });
    try {
      final result = widget.resultId != null
          ? await widget.provider.explainLearningQuizQuestion(
              questionId: widget.questionId,
              resultId: widget.resultId!,
              studentChoice: widget.studentChoice,
              offlineMode: widget.offlineMode,
            )
          : await widget.provider.explainQuestion(
              questionId: widget.questionId,
              attemptId: widget.attemptId!,
              studentChoice: widget.studentChoice,
              offlineMode: widget.offlineMode,
            );
      if (mounted) setState(() => _result = result);
    } catch (error) {
      if (mounted) {
        setState(() {
          _errorMessage = error is StateError
              ? error.message.toString()
              : _errorText(error);
        });
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.78;
    final result = _result;
    return Dialog(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 640, maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Explain This',
                  style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.questionText,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          _answerChip(
                            'Your Answer',
                            widget.yourAnswer,
                            widget.isCorrect
                                ? const Color(0xFFDCFCE7)
                                : const Color(0xFFFEE2E2),
                          ),
                          _answerChip(
                            'Correct Answer',
                            widget.correctAnswer,
                            const Color(0xFFDCFCE7),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (_loading)
                        const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: CircularProgressIndicator(),
                          ),
                        )
                      else if (_errorMessage != null)
                        Text(
                          _errorMessage!.contains('Internet')
                              ? 'Check Internet Connection'
                              : _errorMessage!,
                          style: const TextStyle(color: Color(0xFF991B1B)),
                        )
                      else if (result != null) ...[
                        Text(
                          context.tr('Step-by-Step Explanation'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        SelectableText(result.explanation),
                        const SizedBox(height: 12),
                        Chip(
                          avatar: const Icon(Icons.auto_awesome, size: 16),
                          label: Text(
                            result.cached && widget.offlineMode
                                ? context.tr('Saved Offline')
                                : result.cached
                                    ? context.tr('Cached')
                                    : context.tr('Groq AI'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (_errorMessage != null)
                    TextButton(
                      onPressed: _loading ? null : _loadExplanation,
                      child: const Text('Retry'),
                    ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _answerChip(String label, String answer, Color color) => Chip(
        label: Text('$label: $answer'),
        backgroundColor: color,
        visualDensity: VisualDensity.compact,
      );
}

class _TeacherLearningScreen extends StatefulWidget {
  const _TeacherLearningScreen({
    required this.user,
    required this.provider,
    required this.profileOnly,
  });

  final AuthUserEntity? user;
  final LearningProvider provider;
  final bool profileOnly;

  @override
  State<_TeacherLearningScreen> createState() => _TeacherLearningScreenState();
}

class _TeacherLearningScreenState extends State<_TeacherLearningScreen> {
  final _title = TextEditingController();
  final _grade = TextEditingController(text: AppConstants.defaultGrade);
  final _chapter = TextEditingController();
  final _content = TextEditingController();
  final _materialLink = TextEditingController();
  final _prompt = TextEditingController();
  final _explanation = TextEditingController();
  final _studentSearchController = TextEditingController();
  final _options = List.generate(4, (_) => TextEditingController());
  String _materialSubject = 'Mathematics';
  String _materialType = 'PDF Notes';
  String _questionSubject = 'Mathematics';
  String _plannerSubjectFilter = 'All Subjects';
  String _plannerGradeFilter = 'All';
  String _studentGradeFilter = 'All';
  String _studentSectionFilter = 'All';
  String _studentStatusFilter = 'All';
  String _studentSearch = '';
  String _analyticsSubjectFilter = 'All Subjects';
  String _analyticsGradeFilter = 'All';
  String _analyticsAssessmentFilter = 'All';
  String? _editingMaterialId;
  String? _editingQuestionId;
  int _correctIndex = 0;
  String? _uploadedFilePath;
  String? _uploadedFileName;
  PickedMaterialFile? _selectedMaterialFile;
  bool _isUploading = false;
  bool _isSaving = false;
  bool _isAnalyticsLoading = false;
  final _quizTitle = TextEditingController();
  final _quizChapter = TextEditingController();
  final _quizPrompt = TextEditingController();
  final _quizExplanation = TextEditingController();
  final _quizOptions = List.generate(4, (_) => TextEditingController());
  final _videoTitle = TextEditingController();
  final _videoUrl = TextEditingController();
  final _videoChapter = TextEditingController();
  final _videoDescription = TextEditingController();
  final _videoDuration = TextEditingController();
  int _quizGrade = 8;
  int _quizDuration = 10;
  String _quizExamYear = saamepPastExamYears.first;
  int _quizCorrectIndex = 0;
  bool _quizPublished = false;
  String _editingQuizType = 'CHAPTER_QUIZ';
  String? _editingQuizId;
  String? _selectedQuizId;
  String? _editingQuizQuestionId;
  String _videoSubject = 'Mathematics';
  int _videoGrade = 8;
  bool _isSavingVideo = false;
  List<LearningQuizQuestion> _selectedQuizQuestions = const [];
  bool _loadingQuizQuestions = false;
  final _pastExamPaperTitle = TextEditingController();
  String _pastExamPaperYearValue = saamepPastExamYears.first;
  PickedMaterialFile? _pastExamPaperFile;

  @override
  void dispose() {
    _title.dispose();
    _grade.dispose();
    _chapter.dispose();
    _content.dispose();
    _materialLink.dispose();
    _quizTitle.dispose();
    _quizChapter.dispose();
    _quizPrompt.dispose();
    _quizExplanation.dispose();
    _pastExamPaperTitle.dispose();
    _videoTitle.dispose();
    _videoUrl.dispose();
    _videoChapter.dispose();
    _videoDescription.dispose();
    _videoDuration.dispose();
    _prompt.dispose();
    _explanation.dispose();
    _studentSearchController.dispose();
    for (final option in _options) {
      option.dispose();
    }
    for (final option in _quizOptions) {
      option.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    if (widget.profileOnly) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [_teacherProfile(provider)],
      );
    }
    final contentMaterials = provider.materials
        .where((material) => material.type != 'Past Exam')
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: 'Teacher workspace',
          subtitle:
              'Manage course content, questions and targeted student support.',
          icon: Icons.cast_for_education,
        ),
        const SizedBox(height: 18),
        _SectionHeading(
          title: _editingMaterialId == null
              ? 'Add learning material'
              : 'Edit learning material',
          subtitle:
              'Textbooks, references, PDF notes, past exams and YouTube lessons.',
        ),
        _materialEditor(provider),
        const SizedBox(height: 18),
        _SectionHeading(
          title: 'Uploaded Books & Learning Content',
          subtitle: '${contentMaterials.length} saved materials',
        ),
        if (contentMaterials.isEmpty)
          const _EmptyCard(message: 'No learning materials have been added.')
        else
          ...contentMaterials.map(_materialManagementCard),
        const SizedBox(height: 22),
        const _SectionHeading(
          title: 'Quizzes',
          subtitle: 'Create, manage, and publish Grade 8 timed quizzes.',
        ),
        _quizManagement(provider),
        const SizedBox(height: 22),
        const _SectionHeading(
          title: 'Past Exams',
          subtitle:
              'Create ministry assessments, manage manual MCQs, and upload exam papers.',
        ),
        _quizManagement(provider, pastExams: true),
        const SizedBox(height: 12),
        _pastExamPaperManagement(provider),
        const SizedBox(height: 22),
        const _SectionHeading(
          title: 'Videos',
          subtitle: 'Manage Grade 8 YouTube lessons by subject.',
        ),
        _videoManagement(provider),
        const SizedBox(height: 22),
        _SectionHeading(
          title: _editingQuestionId == null
              ? 'Create chapter MCQ'
              : 'Edit chapter MCQ',
          subtitle: 'Questions appear in the matching student practice quiz.',
        ),
        _questionEditor(provider),
        const SizedBox(height: 18),
        _SectionHeading(
          title: 'Question bank',
          subtitle: '${provider.questions.length} saved questions',
        ),
        if (provider.questions.isEmpty)
          const _EmptyCard(message: 'No questions have been added.')
        else
          ...provider.questions.map(_questionManagementCard),
        const SizedBox(height: 22),
        _teacherAnalytics(provider),
        const SizedBox(height: 22),
        _teacherStudentManagement(provider),
        const SizedBox(height: 22),
        _teacherPlanner(provider),
        if (provider.errorMessage != null) ...[
          const SizedBox(height: 12),
          _InlineError(message: provider.errorMessage!),
        ],
      ],
    );
  }

  Widget _teacherAnalytics(LearningProvider provider) {
    final report = provider.teacherAnalytics;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: 'Teacher Analytics',
          subtitle:
              'Assessment mastery, class outcomes, and actionable remediation.',
        ),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _analyticsSubjectFilter,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    items: [
                      DropdownMenuItem(
                        value: 'All Subjects',
                        child: Text(context.tr('All Subjects')),
                      ),
                      ...provider.subjects.map((subject) => DropdownMenuItem(
                          value: subject,
                          child: Text(context.localizedSubject(subject)))),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _analyticsSubjectFilter = value);
                      unawaited(_reloadTeacherAnalytics(provider));
                    },
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _analyticsGradeFilter,
                    decoration: const InputDecoration(labelText: 'Grade'),
                    items: const [
                      DropdownMenuItem(value: 'All', child: Text('All')),
                      DropdownMenuItem(
                          value: 'Grade 8', child: Text('Grade 8')),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _analyticsGradeFilter = value);
                      unawaited(_reloadTeacherAnalytics(provider));
                    },
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: _analyticsAssessmentFilter,
                    decoration:
                        const InputDecoration(labelText: 'Assessment Type'),
                    items: const [
                      DropdownMenuItem(value: 'All', child: Text('All')),
                      DropdownMenuItem(
                          value: 'Quizzes', child: Text('Quizzes')),
                      DropdownMenuItem(
                          value: 'Past Exams', child: Text('Past Exams')),
                    ],
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _analyticsAssessmentFilter = value);
                      unawaited(_reloadTeacherAnalytics(provider));
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (_isAnalyticsLoading) const LinearProgressIndicator(),
        if (provider.errorMessage != null)
          _InlineError(message: provider.errorMessage!),
        if (report == null)
          const _EmptyCard(message: 'Analytics are not available yet.')
        else ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              _analyticsMetric(
                'Class Average',
                report.classAverage == null
                    ? '—'
                    : '${report.classAverage!.round()}%',
              ),
              _analyticsMetric('Total Attempts', '${report.totalAttempts}'),
              _analyticsMetric(
                'Top Performers (>= 80%)',
                '${report.topPerformers.length}',
              ),
              _analyticsMetric(
                'At-Risk Students (< 50%)',
                '${report.atRiskStudents.length}',
              ),
            ],
          ),
          const SizedBox(height: 14),
          const _SectionHeading(
            title: 'Mastery Distribution',
            subtitle: 'Assessment outcomes across the selected filters.',
          ),
          _analyticsMastery(report),
          const SizedBox(height: 14),
          const _SectionHeading(
            title: 'Chapter & Past Exam Mastery',
            subtitle: 'Weakest areas are listed first.',
          ),
          if (report.chapterBreakdown.isEmpty)
            const _EmptyCard(
                message: 'No chapter assessment results match these filters.')
          else
            ...report.chapterBreakdown.map(_analyticsChapter),
          const SizedBox(height: 14),
          const _SectionHeading(
            title: 'At-Risk Students (< 50%)',
            subtitle: 'Generate or link a targeted Study Plan (UC-06).',
          ),
          if (report.atRiskStudents.isEmpty)
            const _EmptyCard(message: 'No students are currently At-Risk.')
          else
            ...report.atRiskStudents.map(
              (student) => _analyticsAtRiskCard(provider, student),
            ),
          const SizedBox(height: 14),
          const _SectionHeading(
            title: 'Top Performers',
            subtitle: 'Students with an average score of at least 80%.',
          ),
          if (report.topPerformers.isEmpty)
            const _EmptyCard(message: 'No students have an average of 80% yet.')
          else
            ...report.topPerformers.map(
              (student) => Card(
                color: Colors.white,
                child: ListTile(
                  leading: const Icon(
                    Icons.emoji_events_outlined,
                    color: Color(0xFF0D9457),
                  ),
                  title: Text(
                    student.fullName,
                    style: const TextStyle(
                      color: Color(0xFF172033),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  subtitle: Text(
                    '@${student.username} • ${student.gradeSection} • ${student.attemptsCount} attempts',
                  ),
                  trailing: Text(
                    '${student.averageScore.round()}%',
                    style: const TextStyle(
                      color: Color(0xFF0D9457),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  Widget _teacherProfile(LearningProvider provider) {
    final user = context.watch<AuthProvider>().user ?? widget.user;
    final appearance = context.watch<AppearanceProvider>();
    if (user == null) {
      return const _EmptyCard(message: 'Teacher profile is unavailable.');
    }
    final contribution = provider.teacherContributionSummary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: 'Teacher Profile',
          subtitle: 'Account details, security and accessibility preferences.',
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  child: Text(user.fullName
                      .split(RegExp(r'\s+'))
                      .where((part) => part.isNotEmpty)
                      .take(2)
                      .map((part) => part[0].toUpperCase())
                      .join()),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.fullName,
                          style: Theme.of(context).textTheme.titleLarge),
                      Text('@${user.username}'),
                      Text(user.school),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          const Chip(label: Text('Role: Teacher')),
                          const Chip(label: Text('Status: Active')),
                          Chip(label: Text(context.tr('Grade 8'))),
                          Chip(
                            label: Text(
                              'Specialization: ${user.specialization ?? 'Not set'}',
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _profileCount('Books', contribution?.books),
                _profileCount('Quizzes', contribution?.quizzes),
                _profileCount('Past Exams', contribution?.pastExams),
                _profileCount('Videos', contribution?.videos),
                _profileCount('Study Plans', contribution?.studyPlans),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: const Text('Edit profile'),
            subtitle:
                const Text('Change full name or teaching specialization.'),
            onTap: _editTeacherProfile,
          ),
        ),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Dark Mode (Night Mode)'),
                secondary: const Icon(Icons.dark_mode_outlined),
                value: appearance.darkMode,
                onChanged: (value) => unawaited(
                  _saveAppearance(darkMode: value),
                ),
              ),
              SwitchListTile(
                title: const Text('High-Contrast Mode'),
                secondary: const Icon(Icons.contrast_outlined),
                value: appearance.highContrast,
                onChanged: (value) => unawaited(
                  _saveAppearance(highContrast: value),
                ),
              ),
            ],
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: _editTeacherSecurityQuestion,
                  icon: const Icon(Icons.security_outlined),
                  label: const Text('Set security question'),
                ),
                OutlinedButton.icon(
                  onPressed: _changeTeacherPassword,
                  icon: const Icon(Icons.lock_reset),
                  label: Text(user.mustChangePassword
                      ? 'Set permanent password'
                      : 'Change password'),
                ),
                FilledButton.tonalIcon(
                  onPressed: _logoutTeacher,
                  icon: const Icon(Icons.logout),
                  label: const Text('Logout'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _profileCount(String label, int? count) => Chip(
        avatar: const Icon(Icons.check_circle_outline, size: 18),
        label: Text('$label: ${count ?? '—'}'),
      );

  Future<void> _editTeacherProfile() async {
    final auth = context.read<AuthProvider>();
    final user = auth.user ?? widget.user;
    if (user == null) return;
    final fullName = TextEditingController(text: user.fullName);
    const subjects = saamepGrade8Subjects;
    var specialization = subjects.contains(user.specialization)
        ? user.specialization!
        : subjects.first;
    final key = GlobalKey<FormState>();
    try {
      final submitted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Edit teacher profile'),
            content: Form(
              key: key,
              child: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: fullName,
                      maxLength: 120,
                      decoration: const InputDecoration(labelText: 'Full name'),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? 'Full name is required.'
                              : null,
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: specialization,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'Specialization'),
                      items: subjects
                          .map((subject) => DropdownMenuItem(
                                value: subject,
                                child: Text(context.localizedSubject(subject)),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => specialization = value);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (key.currentState!.validate()) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      );
      if (submitted != true || !mounted) return;
      final success = await auth.updateTeacherProfile(
        fullName: fullName.text,
        specialization: specialization,
      );
      if (mounted) {
        _showMessage(success
            ? 'Profile updated.'
            : auth.errorMessage ?? 'Profile update failed.');
      }
    } finally {
      fullName.dispose();
    }
  }

  Future<void> _editTeacherSecurityQuestion() async {
    final answer = TextEditingController();
    const questions = AuthProvider.securityQuestions;
    var question = questions.first;
    final key = GlobalKey<FormState>();
    try {
      final submitted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Set security question'),
            content: Form(
              key: key,
              child: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: question,
                      isExpanded: true,
                      decoration:
                          const InputDecoration(labelText: 'Security question'),
                      items: questions
                          .map((item) => DropdownMenuItem(
                                value: item,
                                child: Text(item),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() => question = value);
                        }
                      },
                    ),
                    TextFormField(
                      controller: answer,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Security answer',
                        helperText:
                            'Your saved answer will not be shown again.',
                      ),
                      validator: (value) =>
                          value == null || value.trim().length < 2
                              ? 'Enter an answer with at least 2 characters.'
                              : null,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (key.currentState!.validate()) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: const Text('Save question'),
              ),
            ],
          ),
        ),
      );
      if (submitted != true || !mounted) return;
      final auth = context.read<AuthProvider>();
      final success = await auth.updateTeacherSecurityQuestion(
        securityQuestion: question,
        securityAnswer: answer.text,
      );
      if (mounted) {
        _showMessage(success
            ? 'Security question updated.'
            : auth.errorMessage ?? 'Security question update failed.');
      }
    } finally {
      answer.dispose();
    }
  }

  Future<void> _changeTeacherPassword() async {
    final auth = context.read<AuthProvider>();
    final user = auth.user ?? widget.user;
    if (user == null) return;
    final currentPassword = TextEditingController();
    final password = TextEditingController();
    final confirmation = TextEditingController();
    final answer = TextEditingController();
    const questions = AuthProvider.securityQuestions;
    var question = questions.first;
    final key = GlobalKey<FormState>();
    try {
      final submitted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(user.mustChangePassword
                ? 'Set permanent credentials'
                : 'Change password'),
            content: Form(
              key: key,
              child: SizedBox(
                width: 440,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!user.mustChangePassword)
                        TextFormField(
                          controller: currentPassword,
                          obscureText: true,
                          decoration: const InputDecoration(
                              labelText: 'Current password'),
                          validator: (value) => value == null || value.isEmpty
                              ? 'Enter the current password.'
                              : null,
                        ),
                      TextFormField(
                        controller: password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'New password',
                          helperText: 'At least 12 characters.',
                        ),
                        validator: (value) => value == null || value.length < 12
                            ? 'Password must be at least 12 characters.'
                            : null,
                      ),
                      TextFormField(
                        controller: confirmation,
                        obscureText: true,
                        decoration: const InputDecoration(
                            labelText: 'Confirm password'),
                        validator: (value) => value != password.text
                            ? 'Passwords do not match.'
                            : null,
                      ),
                      if (user.mustChangePassword) ...[
                        DropdownButtonFormField<String>(
                          initialValue: question,
                          isExpanded: true,
                          decoration: const InputDecoration(
                              labelText: 'Security question'),
                          items: questions
                              .map((item) => DropdownMenuItem(
                                    value: item,
                                    child: Text(item),
                                  ))
                              .toList(),
                          onChanged: (value) {
                            if (value != null) {
                              setDialogState(() => question = value);
                            }
                          },
                        ),
                        TextFormField(
                          controller: answer,
                          obscureText: true,
                          decoration: const InputDecoration(
                              labelText: 'Security answer'),
                          validator: (value) =>
                              value == null || value.trim().length < 2
                                  ? 'Enter a security answer.'
                                  : null,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  if (key.currentState!.validate()) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: const Text('Save password'),
              ),
            ],
          ),
        ),
      );
      if (submitted != true || !mounted) return;
      final bool success;
      if (user.mustChangePassword) {
        success = await auth.completeCredentialSetup(
          newPassword: password.text,
          confirmPassword: confirmation.text,
          securityQuestion: question,
          securityAnswer: answer.text,
        );
      } else {
        success = await auth.changeTeacherPassword(
          currentPassword: currentPassword.text,
          newPassword: password.text,
        );
      }
      if (mounted) {
        _showMessage(success
            ? 'Password updated.'
            : auth.errorMessage ?? 'Password update failed.');
      }
    } finally {
      currentPassword.dispose();
      password.dispose();
      confirmation.dispose();
      answer.dispose();
    }
  }

  Future<void> _saveAppearance({bool? darkMode, bool? highContrast}) async {
    final appearance = context.read<AppearanceProvider>();
    try {
      if (darkMode != null) await appearance.setDarkMode(darkMode);
      if (highContrast != null) {
        await appearance.setHighContrast(highContrast);
      }
    } on Object {
      if (mounted) _showMessage('Appearance preferences could not be saved.');
    }
  }

  Future<void> _logoutTeacher() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text(
          'This clears the active session from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    Object? logoutError;
    try {
      await context.read<AuthProvider>().logout();
    } on AuthFailure catch (error) {
      logoutError = error;
    } finally {
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
      }
    }
    if (logoutError != null && mounted) {
      _showMessage('Local session cleared; remote logout needs a connection.');
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Widget _analyticsMetric(String label, String value) => SizedBox(
        width: 220,
        child: Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(color: Color(0xFF4B5563))),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: const TextStyle(
                    color: Color(0xFF172033),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _analyticsMastery(TeacherAnalyticsReport report) {
    final buckets = [
      ('Excellent (>= 80%)', report.excellent, const Color(0xFF0D9457)),
      ('Good (50-79%)', report.good, const Color(0xFF2468F2)),
      ('At-Risk (< 50%)', report.atRisk, const Color(0xFFDC2626)),
    ];
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final (label, bucket, color) in buckets) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        color: Color(0xFF172033),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text('${bucket.count} • ${bucket.percentage}%'),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: (bucket.percentage / 100).clamp(0.0, 1.0),
                minHeight: 9,
                color: color,
                backgroundColor: const Color(0xFFE5E7EB),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _analyticsChapter(TeacherAnalyticsChapter chapter) => Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${context.localizedSubject(chapter.subject)} • ${chapter.chapter}',
                      style: const TextStyle(
                        color: Color(0xFF172033),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Text(
                    '${chapter.averagePercentage.round()}% • ${chapter.attempts} attempts',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: (chapter.averagePercentage / 100).clamp(0.0, 1.0),
                minHeight: 8,
                color: chapter.averagePercentage < 50
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF2468F2),
                backgroundColor: const Color(0xFFE5E7EB),
              ),
            ],
          ),
        ),
      );

  Widget _analyticsAtRiskCard(
    LearningProvider provider,
    TeacherAnalyticsAtRiskStudent student,
  ) =>
      Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                student.fullName,
                style: const TextStyle(
                  color: Color(0xFF172033),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '@${student.username} • ${student.gradeSection} • ${context.localizedSubject(student.subject)} • ${context.tr(student.examType == 'PAST_EXAM' ? 'Past Exam' : 'Quiz')}: ${student.assessment}',
                style: const TextStyle(color: Color(0xFF4B5563)),
              ),
              Text(
                'Weak chapter: ${student.weakChapter} • ${student.percentage.round()}% • Study plan ${student.studyPlanExists ? 'already exists' : 'not assigned'}',
                style: const TextStyle(color: Color(0xFF4B5563)),
              ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: _isSaving
                      ? null
                      : () => _createAnalyticsStudyPlan(provider, student),
                  icon: const Icon(Icons.playlist_add_check_circle_outlined),
                  label: Text(student.studyPlanExists
                      ? 'Generate Another Study Plan (UC-06)'
                      : 'Generate Study Plan (UC-06)'),
                ),
              ),
            ],
          ),
        ),
      );

  Future<void> _reloadTeacherAnalytics(LearningProvider provider) async {
    setState(() => _isAnalyticsLoading = true);
    try {
      await provider.loadTeacherAnalytics(
        subject: _analyticsSubjectFilter == 'All Subjects'
            ? null
            : _analyticsSubjectFilter,
        grade: 8,
        assessmentType: switch (_analyticsAssessmentFilter) {
          'Quizzes' => 'QUIZZES',
          'Past Exams' => 'PAST_EXAMS',
          _ => null,
        },
      );
    } finally {
      if (mounted) setState(() => _isAnalyticsLoading = false);
    }
  }

  Future<void> _createAnalyticsStudyPlan(
    LearningProvider provider,
    TeacherAnalyticsAtRiskStudent student,
  ) async {
    final duration = await showDialog<int>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Study plan duration'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 3),
            child: const Text('3 days'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 7),
            child: const Text('7 days'),
          ),
        ],
      ),
    );
    if (duration == null || !mounted) return;
    setState(() => _isSaving = true);
    try {
      await provider.assignStudyPlan(
        studentUserId: student.studentUserId,
        subject: student.subject,
        durationDays: duration,
        weakChapters: [student.weakChapter],
      );
      if (!mounted) return;
      await _reloadTeacherAnalytics(provider);
      _message('Study plan sent to ${student.fullName}.');
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _teacherStudentManagement(LearningProvider provider) {
    final students = provider.performance;
    final sections = <String>{'All'};
    for (final student in students) {
      final section = _studentSection(student.gradeSection);
      if (section != null) sections.add(section);
    }
    final visible = students.where((student) {
      final query = _studentSearch.toLowerCase();
      if (!student.fullName.toLowerCase().contains(query) &&
          !student.username.toLowerCase().contains(query) &&
          !student.studentUserId.toLowerCase().contains(query)) {
        return false;
      }
      if (_studentGradeFilter != 'All' &&
          _studentGrade(student.gradeSection) != _studentGradeFilter) {
        return false;
      }
      if (_studentSectionFilter != 'All' &&
          _studentSection(student.gradeSection) != _studentSectionFilter) {
        return false;
      }
      final score = student.averageScore;
      if (_studentStatusFilter == 'At-Risk (< 50%)') {
        return score != null && score < 50;
      }
      if (_studentStatusFilter == 'Good (50-79%)') {
        return score != null && score >= 50 && score < 80;
      }
      if (_studentStatusFilter == 'Excellent (80%+)') {
        return score != null && score >= 80;
      }
      return true;
    }).toList(growable: false);
    final atRiskCount = students
        .where((student) =>
            student.averageScore != null && student.averageScore! < 50)
        .length;
    final grade8Count = students
        .where((student) => _studentGrade(student.gradeSection) == 'Grade 8')
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionHeading(
          title: 'Students • MAU Community School',
          subtitle:
              'Monitor Grade 8 students. At-Risk means an average below 50%.',
        ),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _teacherStudentSummary(
                'Active students', students.length, const Color(0xFF1D4ED8)),
            _teacherStudentSummary(
                'Grade 8', grade8Count, const Color(0xFF0369A1)),
            _teacherStudentSummary(
                'At-Risk (< 50%)', atRiskCount, const Color(0xFFB91C1C)),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _studentSearchController,
          decoration: const InputDecoration(
            labelText: 'Search by student name, username, or ID',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _studentSearch = value.trim()),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 170,
              child: DropdownButtonFormField<String>(
                initialValue: _studentGradeFilter,
                decoration: const InputDecoration(labelText: 'Grade'),
                items: const ['All', 'Grade 8']
                    .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(value),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null)
                    setState(() => _studentGradeFilter = value);
                },
              ),
            ),
            SizedBox(
              width: 150,
              child: DropdownButtonFormField<String>(
                initialValue: _studentSectionFilter,
                decoration: const InputDecoration(labelText: 'Section'),
                items: sections
                    .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(value),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _studentSectionFilter = value);
                  }
                },
              ),
            ),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String>(
                initialValue: _studentStatusFilter,
                decoration: const InputDecoration(labelText: 'Status'),
                items: const [
                  'All',
                  'At-Risk (< 50%)',
                  'Good (50-79%)',
                  'Excellent (80%+)',
                ]
                    .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(value),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _studentStatusFilter = value);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (visible.isEmpty)
          const _EmptyCard(message: 'No students match the selected filters.')
        else
          ...visible.map((student) {
            final score = student.averageScore;
            final status = score == null
                ? 'No attempts'
                : score < 50
                    ? 'At-Risk'
                    : score < 80
                        ? 'Good'
                        : 'Excellent';
            final statusColor = status == 'At-Risk'
                ? const Color(0xFFB91C1C)
                : status == 'Good'
                    ? const Color(0xFF1D4ED8)
                    : status == 'Excellent'
                        ? const Color(0xFF15803D)
                        : const Color(0xFF4B5563);
            return Card(
              child: ListTile(
                onTap: () => _showStudentPerformance(provider, student),
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFEAF1FF),
                  foregroundColor: const Color(0xFF1D4ED8),
                  child: Text(
                    student.fullName
                        .split(RegExp(r'\s+'))
                        .where((part) => part.isNotEmpty)
                        .take(2)
                        .map((part) => part[0].toUpperCase())
                        .join(),
                  ),
                ),
                title: Text(student.fullName),
                subtitle: Text(
                  '@${student.username} • ID ${student.studentUserId}\n'
                  '${student.school.isEmpty ? 'MAU Community School' : student.school} • '
                  '${student.gradeSection ?? 'Grade not set'} • '
                  'Gender: ${student.gender ?? 'Not provided'} • '
                  '${student.attemptsCount} attempts',
                ),
                isThreeLine: true,
                trailing: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(status,
                        style: TextStyle(
                          color: statusColor,
                          fontWeight: FontWeight.w700,
                        )),
                    Text(score == null ? '—' : '${score.toStringAsFixed(1)}%'),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _teacherStudentSummary(String label, int value, Color color) =>
      SizedBox(
        width: 190,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.1),
                  foregroundColor: color,
                  child: const Icon(Icons.groups_outlined),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: const TextStyle(fontSize: 12)),
                      Text('$value',
                          style: const TextStyle(
                              fontSize: 22, fontWeight: FontWeight.w800)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  String? _studentGrade(String? gradeSection) {
    final value = gradeSection ?? '';
    final namedGrade =
        RegExp(r'\b(?:grade|year)\s*8\b', caseSensitive: false).hasMatch(value);
    final compactGrade =
        RegExp(r'^\s*8(?:\s*[-/]\s*[a-z])?\s*$', caseSensitive: false)
            .hasMatch(value);
    return namedGrade || compactGrade ? 'Grade 8' : null;
  }

  String? _studentSection(String? gradeSection) {
    final match = RegExp(
      r'(?:section\s*|[-/]\s*|\s+)([A-Za-z])\s*$',
      caseSensitive: false,
    ).firstMatch(gradeSection ?? '');
    return match?.group(1)?.toUpperCase();
  }

  Future<void> _showStudentPerformance(
    LearningProvider provider,
    StudentPerformance student,
  ) async {
    final detail =
        provider.loadTeacherStudentPerformance(student.studentUserId);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SizedBox(
        height: MediaQuery.sizeOf(sheetContext).height * 0.9,
        child: SafeArea(
          child: FutureBuilder<TeacherStudentDetail>(
            future: detail,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                        'Could not load student performance: ${snapshot.error}'),
                  ),
                );
              }
              final value = snapshot.data!;
              return _teacherStudentDetail(context, provider, value);
            },
          ),
        ),
      ),
    );
  }

  Widget _teacherStudentDetail(
    BuildContext sheetContext,
    LearningProvider provider,
    TeacherStudentDetail detail,
  ) {
    final student = detail.student;
    final weakChaptersBySubject = <String, Set<String>>{};
    for (final item
        in detail.performance.where((item) => item.percentage < 50)) {
      weakChaptersBySubject
          .putIfAbsent(item.subject, () => <String>{})
          .add(item.chapter);
    }
    for (final attempt
        in detail.attempts.where((item) => item.percentage < 50)) {
      for (final item in attempt.review) {
        if (item.chapter.isNotEmpty) {
          weakChaptersBySubject
              .putIfAbsent(attempt.subject, () => <String>{})
              .add(item.chapter);
        }
      }
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Student performance detail',
                    style: Theme.of(sheetContext).textTheme.titleLarge),
              ),
              IconButton(
                onPressed: () => Navigator.pop(sheetContext),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          Expanded(
            child: ListView(
              children: [
                Card(
                  color: const Color(0xFFF8FAFC),
                  child: ListTile(
                    title: Text(student.fullName),
                    subtitle: Text(
                      '@${student.username} • ID ${student.studentUserId}\n'
                      '${student.gradeSection ?? 'Grade not set'} • '
                      'Section ${_studentSection(student.gradeSection) ?? 'Not provided'} • '
                      'Gender: ${student.gender ?? 'Not provided'}\n'
                      '${student.school.isEmpty ? 'MAU Community School' : student.school}\n'
                      'Overall average: ${student.averageScore?.toStringAsFixed(1) ?? 'No attempts'}'
                      '${student.averageScore == null ? '' : '%'} • ${student.attemptsCount} attempts',
                    ),
                    isThreeLine: true,
                  ),
                ),
                const SizedBox(height: 8),
                _SectionHeading(
                  title: 'Subject and chapter performance',
                  subtitle:
                      'Assessment outcomes and the Performance records table.',
                ),
                if (detail.performance.isEmpty)
                  const _EmptyCard(message: 'No chapter performance records.')
                else
                  ...detail.performance.map((item) => Card(
                        child: ListTile(
                          title: Text(
                              '${context.localizedSubject(item.subject)} • ${item.chapter}'),
                          subtitle: Text(
                            '${item.attempts} attempts • ${item.score} correct • '
                            '${item.masteryLevel} • ${item.lastAttemptAt.toLocal()}',
                          ),
                          trailing: Text(
                            '${item.percentage.toStringAsFixed(1)}%',
                            style: TextStyle(
                              color: item.percentage < 50
                                  ? const Color(0xFFB91C1C)
                                  : const Color(0xFF111827),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      )),
                const SizedBox(height: 8),
                _SectionHeading(
                  title: 'Recent quizzes and past exams',
                  subtitle: '${detail.attempts.length} recorded attempts',
                ),
                if (detail.attempts.isEmpty)
                  const _EmptyCard(message: 'No assessment attempts recorded.')
                else
                  ...detail.attempts.take(10).map((attempt) => Card(
                        child: ListTile(
                          leading: Icon(
                            attempt.percentage < 50
                                ? Icons.warning_amber_rounded
                                : Icons.check_circle_outline,
                            color: attempt.percentage < 50
                                ? const Color(0xFFB91C1C)
                                : const Color(0xFF15803D),
                          ),
                          title: Text(
                              '${attempt.assessment} • ${context.localizedSubject(attempt.subject)}'),
                          subtitle: Text(
                            '${attempt.score}/${attempt.total} • ${attempt.percentage}% • '
                            '${attempt.completedAt.toLocal()}',
                          ),
                        ),
                      )),
                const SizedBox(height: 8),
                const _SectionHeading(
                  title: 'Assigned study plans',
                  subtitle:
                      'Plans are also visible to the student and linked parent.',
                ),
                if (detail.studyPlans.isEmpty)
                  const _EmptyCard(message: 'No study plans assigned.')
                else
                  ...detail.studyPlans.map((plan) => Card(
                        child: ListTile(
                          leading: const Icon(Icons.event_note_outlined),
                          title: Text(
                              '${context.localizedSubject(plan.subject)} • ${plan.durationDays} ${context.tr('days')}'),
                          subtitle: Text(
                            'Chapters: ${plan.weakChapters.join(', ')}',
                          ),
                        ),
                      )),
                if (weakChaptersBySubject.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final entry in weakChaptersBySubject.entries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FilledButton.icon(
                        onPressed: () => _sendPerformanceStudyPlan(
                          sheetContext,
                          provider,
                          student,
                          entry.key,
                          entry.value.toList(),
                        ),
                        icon: const Icon(
                            Icons.playlist_add_check_circle_outlined),
                        label: Text(
                          'Create / Send Study Plan (UC-06) • ${entry.key}',
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _sendPerformanceStudyPlan(
    BuildContext sheetContext,
    LearningProvider provider,
    StudentPerformance student,
    String subject,
    List<String> chapters,
  ) async {
    final duration = await showDialog<int>(
      context: sheetContext,
      builder: (context) => SimpleDialog(
        title: const Text('Study plan duration'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 3),
            child: const Text('3 days'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 7),
            child: const Text('7 days'),
          ),
        ],
      ),
    );
    if (duration == null || !sheetContext.mounted) return;
    try {
      await provider.assignStudyPlan(
        studentUserId: student.studentUserId,
        subject: subject,
        durationDays: duration,
        weakChapters: chapters,
      );
      if (!sheetContext.mounted) return;
      Navigator.pop(sheetContext);
      _message('Study plan sent to ${student.fullName}.');
    } catch (error) {
      if (sheetContext.mounted) _message(_errorText(error));
    }
  }

  Widget _materialEditor(LearningProvider provider) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _dropdown(
                label: 'Subject',
                value: _materialSubject,
                values: provider.subjects,
                onChanged: (value) => setState(() => _materialSubject = value),
              ),
              Wrap(
                spacing: 10,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF2563EB),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () => _openBookDialog(provider, 'Textbook'),
                    child: const Text('Textbook'),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF7C3AED),
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () =>
                        _openBookDialog(provider, 'Reference Book'),
                    child: const Text('Recommendation Book'),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const SizedBox(height: 10),
              _gradeDropdown(),
              _textField(_chapter, 'Chapter'),
              _textField(_title, 'Title'),
              DropdownButtonFormField<String>(
                value: _materialType,
                decoration: const InputDecoration(labelText: 'Material type'),
                items: const [
                  'Textbook',
                  'Reference Book',
                  'PDF Notes',
                  'Past Exam',
                  'YouTube Lesson',
                ]
                    .map((type) =>
                        DropdownMenuItem(value: type, child: Text(type)))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _materialType = value);
                },
              ),
              const SizedBox(height: 10),
              _textField(
                _content,
                _materialType == 'YouTube Lesson'
                    ? 'YouTube video URL'
                    : 'Resource text / PDF notes',
                maxLines: 4,
              ),
              if (_materialType != 'YouTube Lesson')
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed:
                            _isUploading ? null : () => _pickMaterialFile(),
                        icon: _isUploading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.upload_file),
                        label: Text(
                          _isUploading ? 'Selecting…' : 'Select PDF/Word File',
                        ),
                      ),
                      if (_selectedMaterialFile != null)
                        Text(_selectedMaterialFile!.name)
                      else if (_uploadedFileName != null)
                        Text(_uploadedFileName!),
                    ],
                  ),
                ),
              if (_materialType != 'YouTube Lesson')
                _textField(
                  _materialLink,
                  'Paste PDF / Word / Google Drive Link',
                ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _isSaving ? null : () => _saveMaterial(provider),
                    icon: const Icon(Icons.save_outlined),
                    label: Text(_editingMaterialId == null
                        ? 'Save material'
                        : 'Update material'),
                  ),
                  if (_editingMaterialId != null)
                    TextButton(
                      onPressed: _cancelMaterialEdit,
                      child: const Text('Cancel edit'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _videoManagement(LearningProvider provider) {
    final visible = provider.videos
        .where((video) =>
            video.subject == _videoSubject && video.grade == _videoGrade)
        .toList(growable: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _dropdown(
                  label: 'Subject',
                  value: _videoSubject,
                  values: provider.subjects,
                  onChanged: (value) => setState(() => _videoSubject = value),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: _videoGrade,
                  decoration: const InputDecoration(labelText: 'Grade'),
                  items: const [7, 8]
                      .map((grade) => DropdownMenuItem(
                            value: grade,
                            child: Text('Grade $grade'),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _videoGrade = value);
                  },
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () => _openVideoEditor(provider),
                    icon: const Icon(Icons.add),
                    label: const Text('Add YouTube Video'),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (visible.isEmpty)
          const _EmptyCard(
            message:
                'No YouTube videos are available for this subject and grade.',
          )
        else
          for (final video in visible)
            Card(
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Image.network(
                    video.thumbnailUrl,
                    height: 190,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(
                      height: 120,
                      child: Center(
                        child: Icon(Icons.play_circle_outline, size: 40),
                      ),
                    ),
                  ),
                  ListTile(
                    title: Text(
                      video.title,
                      style: const TextStyle(
                        color: Color(0xFF172033),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      '${context.localizedSubject(video.subject)} • ${context.tr('Grade')} ${video.grade} • ${video.chapter}'
                      '${video.durationSeconds == null ? '' : ' • ${video.durationSeconds}s'}'
                      '${video.description?.isNotEmpty == true ? '\n${video.description}' : ''}',
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        TextButton.icon(
                          onPressed: () => showYoutubeVideoPlayer(
                            context,
                            videoUrl: video.videoUrl,
                            title: video.title,
                          ),
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('Watch / Preview'),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              _openVideoEditor(provider, video: video),
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit'),
                        ),
                        TextButton.icon(
                          onPressed: () => _confirmDeleteVideo(provider, video),
                          icon: const Icon(Icons.delete_outline),
                          label: const Text('Delete'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Future<void> _openVideoEditor(
    LearningProvider provider, {
    LearningVideo? video,
  }) async {
    _videoTitle.text = video?.title ?? '';
    _videoUrl.text = video?.videoUrl ?? '';
    _videoChapter.text = video?.chapter ?? '';
    _videoDescription.text = video?.description ?? '';
    _videoDuration.text = video?.durationSeconds?.toString() ?? '';
    var subject = video?.subject ?? _videoSubject;
    var grade = video?.grade ?? _videoGrade;
    var formError = '';
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title:
              Text(video == null ? 'Add YouTube Video' : 'Edit YouTube Video'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: _videoTitle,
                    decoration: const InputDecoration(labelText: 'Video Title'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _videoUrl,
                    decoration: const InputDecoration(
                      labelText: 'YouTube URL',
                      hintText: 'youtube.com/watch?v=... or youtu.be/...',
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: subject,
                    decoration: const InputDecoration(labelText: 'Subject'),
                    items: provider.subjects
                        .map((item) => DropdownMenuItem(
                              value: item,
                              child: Text(item),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => subject = value);
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<int>(
                    value: grade,
                    decoration: const InputDecoration(labelText: 'Grade'),
                    items: const [7, 8]
                        .map((item) => DropdownMenuItem(
                              value: item,
                              child: Text('Grade $item'),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) setDialogState(() => grade = value);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _videoChapter,
                    decoration: const InputDecoration(labelText: 'Chapter'),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _videoDuration,
                    decoration: const InputDecoration(
                      labelText: 'Duration (seconds, optional)',
                    ),
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _videoDescription,
                    decoration: const InputDecoration(
                      labelText: 'Description (optional)',
                    ),
                    maxLines: 3,
                  ),
                  if (formError.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formError,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: _isSavingVideo
                  ? null
                  : () async {
                      final title = _videoTitle.text.trim();
                      final chapter = _videoChapter.text.trim();
                      final url = _videoUrl.text.trim();
                      final durationText = _videoDuration.text.trim();
                      final duration = durationText.isEmpty
                          ? null
                          : int.tryParse(durationText);
                      if (title.isEmpty ||
                          chapter.isEmpty ||
                          !const [7, 8].contains(grade) ||
                          (durationText.isNotEmpty &&
                              (duration == null || duration < 1))) {
                        setDialogState(
                          () => formError = 'Please fill all required fields',
                        );
                        return;
                      }
                      if (extractYouTubeVideoId(url) == null) {
                        setDialogState(
                          () => formError = 'Invalid URL Format',
                        );
                        return;
                      }
                      setState(() => _isSavingVideo = true);
                      try {
                        await provider.saveLearningVideo(
                          LearningVideoDraft(
                            subject: subject,
                            grade: grade,
                            chapter: chapter,
                            title: title,
                            videoUrl: url,
                            description: _videoDescription.text.trim().isEmpty
                                ? null
                                : _videoDescription.text.trim(),
                            durationSeconds: duration,
                          ),
                          id: video?.id,
                        );
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } catch (error) {
                        if (dialogContext.mounted) {
                          setDialogState(() => formError = _errorText(error));
                        }
                      } finally {
                        if (mounted) setState(() => _isSavingVideo = false);
                      }
                    },
              child: Text(video == null ? 'Save Video' : 'Update Video'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    _videoSubject = subject;
    _videoGrade = grade;
    setState(() {});
  }

  Future<void> _confirmDeleteVideo(
    LearningProvider provider,
    LearningVideo video,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete video?'),
        content: Text('Delete "${video.title}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await provider.deleteLearningVideo(video.id);
    } catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  Widget _quizManagement(
    LearningProvider provider, {
    bool pastExams = false,
  }) {
    final visible = (pastExams ? provider.pastExams : provider.quizzes)
        .where((quiz) =>
            quiz.subject == _questionSubject && quiz.grade == _quizGrade)
        .toList();
    final selected =
        visible.where((quiz) => quiz.id == _selectedQuizId).toList();
    final selectedQuiz = selected.isEmpty ? null : selected.first;

    return Column(
      children: [
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _dropdown(
                  label: 'Subject',
                  value: _questionSubject,
                  values: provider.subjects,
                  onChanged: (value) => setState(() {
                    _questionSubject = value;
                    _selectedQuizId = null;
                    _selectedQuizQuestions = const [];
                  }),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: _quizGrade,
                  decoration: const InputDecoration(labelText: 'Grade'),
                  items: const [
                    DropdownMenuItem(value: 8, child: Text('Grade 8')),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _quizGrade = value;
                        _selectedQuizId = null;
                        _selectedQuizQuestions = const [];
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => _openManagedQuizDialog(
                              provider,
                              examType:
                                  pastExams ? 'PAST_EXAM' : 'CHAPTER_QUIZ',
                            ),
                    icon: const Icon(Icons.add),
                    label: Text(
                      pastExams ? 'Create New Past Exam' : 'Create New Quiz',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (visible.isEmpty)
          _EmptyCard(
            message: pastExams
                ? 'No Past Exams have been created for this subject and grade.'
                : 'No quizzes have been created for this subject and grade.',
          )
        else
          for (final quiz in visible)
            Card(
              color: Colors.white,
              child: ListTile(
                title: Text(
                  quiz.title,
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _quizMetadataBadge(quiz.subject),
                      _quizMetadataBadge('Grade ${quiz.grade}'),
                      _quizMetadataBadge(
                        pastExams
                            ? quiz.examYear ?? quiz.chapter
                            : quiz.chapter,
                      ),
                      _quizMetadataBadge('${quiz.durationMinutes} min'),
                      _quizMetadataBadge('${quiz.questionCount} questions'),
                      _quizMetadataBadge(
                        quiz.isPublished ? 'Published' : 'Draft',
                      ),
                    ],
                  ),
                ),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: pastExams
                          ? 'Manage Past Exam questions'
                          : 'Manage quiz questions',
                      color: const Color(0xFF1F2937),
                      onPressed: () {
                        setState(() => _editingQuizId = null);
                        _selectManagedQuiz(provider, quiz);
                      },
                      icon: const Icon(Icons.list_alt),
                    ),
                    IconButton(
                      tooltip: pastExams ? 'Edit Past Exam' : 'Edit quiz',
                      color: const Color(0xFF1F2937),
                      onPressed: () => _editManagedQuiz(provider, quiz),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: 'Delete quiz',
                      color: const Color(0xFFB91C1C),
                      onPressed: () => _deleteManagedQuiz(provider, quiz),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
        if (selectedQuiz != null) ...[
          const SizedBox(height: 12),
          _SectionHeading(
            title: 'Manage questions • ${selectedQuiz.title}',
            subtitle: 'Add, edit, or delete manual multiple-choice questions.',
          ),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _textField(_quizPrompt, 'Question Text', maxLines: 3),
                  for (var index = 0; index < _quizOptions.length; index++)
                    _textField(
                      _quizOptions[index],
                      'Option ${String.fromCharCode(65 + index)}',
                    ),
                  DropdownButtonFormField<int>(
                    value: _quizCorrectIndex,
                    decoration:
                        const InputDecoration(labelText: 'Correct answer'),
                    items: List.generate(
                      4,
                      (index) => DropdownMenuItem(
                        value: index,
                        child: Text(String.fromCharCode(65 + index)),
                      ),
                    ),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _quizCorrectIndex = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  _textField(
                    _quizExplanation,
                    'Explanation',
                    maxLines: 3,
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () => _saveManagedQuizQuestion(
                              provider,
                              selectedQuiz,
                            ),
                    icon: const Icon(Icons.add),
                    label: Text(
                      _editingQuizQuestionId == null
                          ? 'Add question'
                          : 'Update question',
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_loadingQuizQuestions)
            const Center(child: CircularProgressIndicator())
          else if (_selectedQuizQuestions.isEmpty)
            _EmptyCard(
              message: pastExams
                  ? 'Add at least one MCQ before publishing this Past Exam.'
                  : 'Add at least one MCQ before publishing this quiz.',
            )
          else
            ..._selectedQuizQuestions.map(
              (question) => _managedQuizQuestionCard(
                provider,
                selectedQuiz,
                question,
              ),
            ),
        ],
      ],
    );
  }

  Widget _pastExamPaperManagement(LearningProvider provider) {
    final papers = provider.materials
        .where((material) =>
            material.type == 'Past Exam' &&
            material.subject == _questionSubject &&
            material.grade == 'Grade $_quizGrade')
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _SectionHeading(
          title: 'Past Exam Papers',
          subtitle:
              'Upload, open, replace, or delete PDF and Word exam papers.',
        ),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEAF1FF),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Current filter: $_questionSubject • Grade 8',
                    style: const TextStyle(
                      color: Color(0xFF173B75),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                _textField(_pastExamPaperTitle, 'Exam title'),
                DropdownButtonFormField<String>(
                  value: _pastExamPaperYearValue,
                  decoration: const InputDecoration(labelText: 'Exam year'),
                  items: saamepPastExamYears
                      .map((year) => DropdownMenuItem(
                            value: year,
                            child: Text(year),
                          ))
                      .toList(),
                  onChanged: (year) {
                    if (year != null) {
                      setState(() => _pastExamPaperYearValue = year);
                    }
                  },
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 10,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _isUploading ? null : _pickPastExamPaper,
                        icon: const Icon(Icons.upload_file),
                        label: const Text('Upload PDF / Word'),
                      ),
                      if (_pastExamPaperFile != null)
                        Text(_pastExamPaperFile!.name),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton(
                    onPressed:
                        _isSaving ? null : () => _savePastExamPaper(provider),
                    child: const Text('Save Past Exam Paper'),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (papers.isEmpty)
          const _EmptyCard(message: 'No Past Exam papers have been uploaded.')
        else
          ...papers.map(_materialManagementCard),
      ],
    );
  }

  Future<void> _pickPastExamPaper() async {
    setState(() => _isUploading = true);
    try {
      final file = await pickMaterialFile();
      if (file != null && mounted) {
        setState(() => _pastExamPaperFile = file);
      }
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _savePastExamPaper(LearningProvider provider) async {
    final file = _pastExamPaperFile;
    final title = _pastExamPaperTitle.text.trim();
    final year = _pastExamPaperYearValue;
    if (file == null || title.isEmpty) {
      _message('Please fill all required fields');
      return;
    }
    setState(() => _isSaving = true);
    try {
      await provider.uploadMaterial(
        MaterialDraft(
          title: title,
          type: 'Past Exam',
          subject: _questionSubject,
          grade: 'Grade 8',
          chapter: year,
          examYear: year,
        ),
        fileName: file.name,
        bytes: file.bytes,
      );
      if (!mounted) return;
      setState(() {
        _pastExamPaperTitle.clear();
        _pastExamPaperYearValue = saamepPastExamYears.first;
        _pastExamPaperFile = null;
      });
      _message('Past Exam paper saved.');
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _questionEditor(LearningProvider provider) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _dropdown(
                label: 'Subject',
                value: _questionSubject,
                values: provider.subjects,
                onChanged: (value) => setState(() => _questionSubject = value),
              ),
              const SizedBox(height: 10),
              _gradeDropdown(),
              _textField(_chapter, 'Chapter'),
              _textField(_prompt, 'Question', maxLines: 3),
              for (var index = 0; index < _options.length; index++)
                _textField(_options[index], 'Option ${index + 1}'),
              DropdownButtonFormField<int>(
                value: _correctIndex,
                decoration: const InputDecoration(labelText: 'Correct option'),
                items: List.generate(
                  _options.length,
                  (index) => DropdownMenuItem(
                    value: index,
                    child: Text('Option ${index + 1}'),
                  ),
                ),
                onChanged: (value) {
                  if (value != null) setState(() => _correctIndex = value);
                },
              ),
              const SizedBox(height: 10),
              _textField(_explanation, 'Optional explanation', maxLines: 3),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(
                    onPressed: _isSaving ? null : () => _saveQuestion(provider),
                    icon: const Icon(Icons.quiz_outlined),
                    label: Text(
                        _editingQuestionId == null ? 'Save MCQ' : 'Update MCQ'),
                  ),
                  if (_editingQuestionId != null)
                    TextButton(
                      onPressed: _cancelQuestionEdit,
                      child: const Text('Cancel edit'),
                    ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _teacherPlanner(LearningProvider provider) {
    final queue = provider.studyPlanQueue.where((item) {
      return item.grade == 8 &&
          (_plannerGradeFilter == 'All' ||
              item.grade == int.parse(_plannerGradeFilter)) &&
          (_plannerSubjectFilter == 'All Subjects' ||
              item.subject == _plannerSubjectFilter);
    }).toList();
    final plans = provider.studyPlans.where((plan) {
      final student = provider.performance
          .where((item) => item.studentUserId == plan.studentUserId)
          .firstOrNull;
      final grade = plan.grade ?? _gradeFromSection(student?.gradeSection);
      return grade == 8 &&
          (_plannerGradeFilter == 'All' ||
              grade == int.parse(_plannerGradeFilter)) &&
          (_plannerSubjectFilter == 'All Subjects' ||
              plan.subject == _plannerSubjectFilter);
    }).toList()
      ..sort((left, right) => right.createdAt.compareTo(left.createdAt));
    final pendingCount = queue.where((item) => !item.studyPlanExists).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeading(
          title: 'Planner',
          subtitle:
              'Create, send, and track personalized 3-day or 7-day study plans.',
        ),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _PlannerMetric(
              label: 'At-risk students needing a plan',
              value: '$pendingCount',
              icon: Icons.warning_amber_rounded,
              color: const Color(0xFFB42318),
            ),
            _PlannerMetric(
              label: 'Active study plans',
              value: '${plans.length}',
              icon: Icons.event_note_rounded,
              color: const Color(0xFF175CD3),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            SizedBox(
              width: 180,
              child: DropdownButtonFormField<String>(
                value: _plannerGradeFilter,
                decoration: const InputDecoration(labelText: 'Grade'),
                items: const [
                  DropdownMenuItem(value: 'All', child: Text('All Grades')),
                  DropdownMenuItem(value: '8', child: Text('Grade 8')),
                ],
                onChanged: (value) => setState(
                  () => _plannerGradeFilter = value ?? 'All',
                ),
              ),
            ),
            SizedBox(
              width: 240,
              child: DropdownButtonFormField<String>(
                value: _plannerSubjectFilter,
                decoration: const InputDecoration(labelText: 'Subject'),
                items: [
                  DropdownMenuItem(
                    value: 'All Subjects',
                    child: Text(context.tr('All Subjects')),
                  ),
                  ...provider.subjects.map(
                    (subject) => DropdownMenuItem(
                      value: subject,
                      child: Text(context.localizedSubject(subject)),
                    ),
                  ),
                ],
                onChanged: (value) => setState(
                  () => _plannerSubjectFilter = value ?? 'All Subjects',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        const _SectionHeading(
          title: 'Students Needing a Study Plan',
          subtitle: 'Assessment attempts below 50% are listed for remediation.',
        ),
        if (queue.isEmpty)
          const _EmptyCard(
            message:
                'No students have scored below 50% for the selected filters.',
          )
        else
          ...queue.map((item) {
            final section = item.gradeSection.isEmpty
                ? 'Grade ${item.grade}'
                : item.gradeSection;
            return Card(
              color: Colors.white,
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFFFFE4E2),
                  foregroundColor: const Color(0xFFB42318),
                  child: Text('${item.percentage.round()}%'),
                ),
                title: Text(
                  item.fullName,
                  style: const TextStyle(
                    color: Color(0xFF172033),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '@${item.username} • $section • ${context.localizedSubject(item.subject)}\n'
                  '${item.assessment} • ${item.weakChapter} • '
                  '${item.score}/${item.total} (${item.percentage.round()}%)\n'
                  '${item.studyPlanExists ? 'A matching study plan exists' : 'No matching study plan yet'}',
                ),
                isThreeLine: true,
                trailing: FilledButton.tonalIcon(
                  onPressed: () => _openStudyPlanBuilder(
                    provider,
                    queueItem: item,
                  ),
                  icon: const Icon(Icons.auto_awesome_outlined),
                  label: Text(
                    item.studyPlanExists ? 'Edit Plan' : 'Create 3/7-Day Plan',
                  ),
                ),
              ),
            );
          }),
        const SizedBox(height: 18),
        const _SectionHeading(
          title: 'Active & Sent Study Plans',
          subtitle: 'Review progress, edit roadmaps, or remove plans.',
        ),
        if (plans.isEmpty)
          const _EmptyCard(message: 'No study plans match these filters.')
        else
          ...plans.map((plan) => _teacherStudyPlanCard(provider, plan)),
      ],
    );
  }

  Widget _teacherStudyPlanCard(
    LearningProvider provider,
    LearningStudyPlan plan,
  ) {
    final student = provider.performance
        .where((item) => item.studentUserId == plan.studentUserId)
        .firstOrNull;
    final grade = plan.grade ?? _gradeFromSection(student?.gradeSection);
    final resourceCount = plan.attachedMaterialIds.length +
        plan.attachedVideoIds.length +
        plan.attachedQuizIds.length;
    return Card(
      color: Colors.white,
      child: ExpansionTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFEAF2FF),
          child: Icon(Icons.event_note_outlined, color: Color(0xFF175CD3)),
        ),
        title: Text(
          '${student?.fullName ?? context.tr('Student')} • ${context.localizedSubject(plan.subject)}',
          style: const TextStyle(
            color: Color(0xFF172033),
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          'Grade ${grade ?? '—'} • ${plan.durationDays}-Day Plan • '
          '$resourceCount resources • ${plan.isCompleted ? 'Completed ✓' : 'Active'} • '
          '${plan.completedDayCount} / ${plan.durationDays} days '
          '(${(plan.completedDayCount * 100 / plan.durationDays).round()}%)\n'
          '${plan.weakTopic.isEmpty ? plan.weakChapters.join(', ') : plan.weakTopic}',
        ),
        children: [
          if (plan.guidance.trim().isNotEmpty)
            ListTile(
              dense: true,
              title: const Text('Teacher guidance'),
              subtitle: Text(plan.guidance),
            ),
          for (final day in plan.days)
            ListTile(
              dense: true,
              leading: Icon(
                day.completed ? Icons.check_circle : Icons.circle_outlined,
                color: day.completed
                    ? const Color(0xFF12B76A)
                    : const Color(0xFF667085),
              ),
              title: Text('Day ${day.day} • ${day.chapter}'),
              subtitle: Text(
                [
                  if (day.focus.isNotEmpty) day.focus,
                  ...day.tasks,
                ].join(' · '),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            child: Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _openStudyPlanBuilder(
                    provider,
                    plan: plan,
                  ),
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit'),
                ),
                OutlinedButton.icon(
                  onPressed: () => _confirmDelete(
                    title: 'Delete study plan?',
                    action: () => provider.deleteStudyPlan(plan.id),
                  ),
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Delete'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openStudyPlanBuilder(
    LearningProvider provider, {
    TeacherStudyPlanQueueItem? queueItem,
    LearningStudyPlan? plan,
  }) async {
    if (queueItem?.grade != null && queueItem!.grade != 8 ||
        plan?.grade != null && plan!.grade != 8) {
      return;
    }
    final targetStudentId = queueItem?.studentUserId ?? plan?.studentUserId;
    if (targetStudentId == null) return;
    final student = provider.performance
        .where((item) => item.studentUserId == targetStudentId)
        .firstOrNull;
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _StudyPlanBuilderDialog(
        provider: provider,
        subjects: provider.subjects,
        studentUserId: targetStudentId,
        studentName: queueItem?.fullName ?? student?.fullName ?? 'Student',
        grade: queueItem?.grade ??
            plan?.grade ??
            _gradeFromSection(student?.gradeSection) ??
            7,
        subject: queueItem?.subject ?? plan?.subject ?? 'Mathematics',
        weakChapter:
            queueItem?.weakChapter ?? plan?.weakChapters.firstOrNull ?? '',
        score: queueItem?.percentage ?? plan?.triggerScore,
        triggerAssessment: queueItem?.assessment ?? plan?.triggerAssessment,
        existingPlan: plan ??
            (queueItem == null
                ? null
                : provider.studyPlans
                    .where((item) =>
                        item.studentUserId == targetStudentId &&
                        item.subject == queueItem.subject &&
                        item.weakChapters.contains(queueItem.weakChapter))
                    .firstOrNull),
      ),
    );
    if (saved == true && mounted) {
      _message('Study plan saved and shared with the student and parent.');
    }
  }

  Widget _materialManagementCard(LearningMaterial material) {
    final isBook =
        const {'textbook', 'recommendation'}.contains(material.bookCategory) ||
            const {'Textbook', 'Reference Book', 'Recommendation Book'}
                .contains(material.type);
    final isPastExamPaper = material.type == 'Past Exam';
    final subtitle = isBook
        ? '${material.fileName ?? material.type} • ${material.grade}'
        : [
            material.subject,
            material.grade,
            if ((material.examYear ?? material.chapter).isNotEmpty)
              material.examYear ?? material.chapter,
            material.type,
          ].join(' • ');
    return Card(
      color: Colors.white,
      child: ListTile(
        title: Text(material.title),
        subtitle: isPastExamPaper
            ? Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _quizMetadataBadge(material.subject),
                    _quizMetadataBadge(material.grade),
                    _quizMetadataBadge(
                      material.examYear ?? material.chapter,
                    ),
                    _quizMetadataBadge(
                      material.fileName?.split('.').last.toUpperCase() ??
                          'PDF / Word',
                    ),
                  ],
                ),
              )
            : Text(subtitle),
        isThreeLine: !isBook,
        trailing: Wrap(
          children: [
            IconButton(
              tooltip: 'Open / preview material',
              onPressed: () async {
                try {
                  final url =
                      await widget.provider.createPdfDownloadUrl(material.id);
                  final opened = await openExternalUrl(url);
                  if (!opened && mounted) {
                    _message('Could not open the material.');
                  }
                } catch (error) {
                  if (mounted) _message(_errorText(error));
                }
              },
              icon: const Icon(Icons.open_in_new),
            ),
            IconButton(
              tooltip: isBook ? 'Edit book' : 'Edit material',
              onPressed: () => isBook
                  ? _openBookDialog(
                      widget.provider,
                      material.type,
                      existing: material,
                    )
                  : _editMaterial(material),
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Delete material',
              onPressed: () => _confirmDelete(
                title: 'Delete material?',
                action: () => widget.provider.deleteMaterial(material.id),
              ),
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _questionManagementCard(LearningQuestion question) => Card(
        child: ListTile(
          title: Text(question.prompt),
          subtitle: Text(
              '${context.localizedSubject(question.subject)} • ${context.tr('Grade')} ${question.grade} • ${question.chapter}'),
          isThreeLine: true,
          trailing: Wrap(
            children: [
              IconButton(
                tooltip: 'Edit question',
                onPressed: () => _editQuestion(question),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: 'Delete question',
                onPressed: () => _confirmDelete(
                  title: 'Delete question?',
                  action: () => widget.provider.deleteQuestion(question.id),
                ),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
      );

  Widget _dropdown({
    required String label,
    required String value,
    required List<String> values,
    required ValueChanged<String> onChanged,
  }) =>
      DropdownButtonFormField<String>(
        value: values.contains(value) ? value : values.first,
        decoration: InputDecoration(labelText: label),
        items: values
            .map((item) => DropdownMenuItem(value: item, child: Text(item)))
            .toList(),
        onChanged: (item) {
          if (item != null) onChanged(item);
        },
      );

  Widget _gradeDropdown() {
    final grade = AppConstants.gradeLevel(_grade.text);
    return DropdownButtonFormField<int>(
      key: ValueKey('learning-grade-$grade'),
      initialValue: grade,
      decoration: const InputDecoration(labelText: 'Grade'),
      items: AppConstants.gradeLevels
          .map((value) => DropdownMenuItem<int>(
                value: value,
                child: Text(AppConstants.gradeLabel(value)),
              ))
          .toList(),
      onChanged: (value) {
        if (value != null) {
          setState(() => _grade.text = AppConstants.gradeLabel(value));
        }
      },
    );
  }

  Widget _textField(
    TextEditingController controller,
    String label, {
    int maxLines = 1,
  }) =>
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: TextField(
          controller: controller,
          minLines: maxLines == 1 ? 1 : 2,
          maxLines: maxLines,
          decoration: InputDecoration(labelText: label),
        ),
      );

  Future<void> _pickMaterialFile() async {
    setState(() => _isUploading = true);
    try {
      final file = await pickMaterialFile();
      if (file == null) {
        return;
      }
      if (!mounted) return;
      setState(() {
        _selectedMaterialFile = file;
        _uploadedFileName = file.name;
        _materialLink.clear();
      });
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  Future<void> _openBookDialog(
    LearningProvider provider,
    String type, {
    LearningMaterial? existing,
  }) async {
    var subject = provider.subjects.contains(existing?.subject)
        ? existing!.subject
        : provider.subjects.first;
    var grade = AppConstants.gradeLevel(existing?.grade);
    var bookType = existing == null
        ? type
        : existing.type == 'Reference Book' ||
                existing.bookCategory == 'recommendation'
            ? 'Reference Book'
            : 'Textbook';
    final linkController = TextEditingController(
      text: existing?.sourceType == 'link' ? existing?.fileUrl ?? '' : '',
    );
    final existingFilePath = existing?.filePath;
    var fileName = existing?.fileName ?? existingFilePath?.split('/').last;
    PickedMaterialFile? selectedFile;
    var isSaving = false;

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => Theme(
            data: Theme.of(dialogContext).copyWith(
              scaffoldBackgroundColor: const Color(0xFFF5F7FB),
              cardColor: Colors.white,
              textTheme: Theme.of(dialogContext).textTheme.apply(
                    bodyColor: const Color(0xFF111827),
                    displayColor: const Color(0xFF111827),
                  ),
            ),
            child: AlertDialog(
              backgroundColor: Colors.white,
              title: Text(
                existing != null
                    ? 'Edit Book'
                    : type == 'Textbook'
                        ? 'Upload Textbook'
                        : 'Upload Recommendation Book',
                style: const TextStyle(color: Color(0xFF111827)),
              ),
              content: SizedBox(
                width: 520,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String>(
                        key: ValueKey('learning-book-subject-$subject'),
                        isExpanded: true,
                        initialValue: subject,
                        decoration: const InputDecoration(labelText: 'Subject'),
                        items: provider.subjects
                            .map((value) => DropdownMenuItem(
                                  value: value,
                                  child: Text(value),
                                ))
                            .toList(),
                        onChanged: isSaving
                            ? null
                            : (value) {
                                if (value != null) {
                                  setDialogState(() => subject = value);
                                }
                              },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        key: ValueKey('learning-book-grade-$grade'),
                        isExpanded: true,
                        initialValue: grade,
                        decoration: const InputDecoration(labelText: 'Grade'),
                        items: AppConstants.gradeLevels
                            .map((value) => DropdownMenuItem<int>(
                                  value: value,
                                  child: Text(AppConstants.gradeLabel(value)),
                                ))
                            .toList(),
                        onChanged: isSaving
                            ? null
                            : (value) {
                                if (value != null) {
                                  setDialogState(() => grade = value);
                                }
                              },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        key: ValueKey('learning-book-type-$bookType'),
                        isExpanded: true,
                        initialValue: bookType,
                        decoration: const InputDecoration(
                          labelText: 'Material type',
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'Textbook',
                            child: Text('Textbook'),
                          ),
                          DropdownMenuItem(
                            value: 'Reference Book',
                            child: Text('Recommendation Book'),
                          ),
                        ],
                        onChanged: isSaving
                            ? null
                            : (value) {
                                if (value != null) {
                                  setDialogState(() => bookType = value);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          fileName ?? 'No file selected',
                          style: Theme.of(dialogContext).textTheme.bodySmall,
                        ),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  try {
                                    final file = await pickMaterialFile();
                                    if (file != null && dialogContext.mounted) {
                                      setDialogState(() {
                                        selectedFile = file;
                                        fileName = file.name;
                                        linkController.clear();
                                      });
                                    }
                                  } catch (error) {
                                    if (dialogContext.mounted) {
                                      ScaffoldMessenger.of(dialogContext)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text(_errorText(error)),
                                        ),
                                      );
                                    }
                                  }
                                },
                          icon: const Icon(Icons.upload_file),
                          label: Text(
                            fileName == null
                                ? 'Upload PDF / Word'
                                : 'Replace file',
                          ),
                        ),
                      ),
                      TextField(
                        controller: linkController,
                        keyboardType: TextInputType.url,
                        onChanged: (value) {
                          if (value.trim().isNotEmpty) {
                            setDialogState(() {
                              selectedFile = null;
                              fileName = null;
                            });
                          }
                        },
                        decoration: const InputDecoration(
                          labelText: 'Paste PDF / Word / Google Drive Link',
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed:
                      isSaving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final link = linkController.text.trim();
                          if (selectedFile == null &&
                              link.isEmpty &&
                              existingFilePath == null) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Pick a PDF / Word file or paste a PDF / '
                                  'Word / Google Drive link.',
                                ),
                              ),
                            );
                            return;
                          }
                          setDialogState(() => isSaving = true);
                          final visibleType = bookType == 'Reference Book'
                              ? 'Recommendation Book'
                              : bookType;
                          final title = fileName == null
                              ? '$subject ${AppConstants.gradeLabel(grade)} '
                                  '$visibleType'
                              : fileName!.replaceFirst(
                                  RegExp(r'\.[^.]+$'),
                                  '',
                                );
                          final draft = MaterialDraft(
                            title: title,
                            type: bookType,
                            subject: subject,
                            grade: AppConstants.gradeLabel(grade),
                            chapter: '',
                            filePath: existingFilePath,
                          );
                          try {
                            final file = selectedFile;
                            if (file != null) {
                              await provider.uploadMaterial(
                                draft,
                                fileName: file.name,
                                bytes: file.bytes,
                                id: existing?.id,
                              );
                            } else if (link.isNotEmpty) {
                              await provider.saveMaterialLink(
                                draft,
                                url: link,
                                id: existing?.id,
                              );
                            } else {
                              await provider.saveMaterial(
                                draft,
                                id: existing?.id,
                              );
                            }
                            if (!dialogContext.mounted) return;
                            Navigator.pop(dialogContext);
                            if (mounted) {
                              _message(existing == null
                                  ? 'Book published.'
                                  : 'Book updated.');
                            }
                          } catch (error) {
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(content: Text(_errorText(error))),
                              );
                            }
                          } finally {
                            if (dialogContext.mounted) {
                              setDialogState(() => isSaving = false);
                            }
                          }
                        },
                  child: Text(isSaving ? 'Saving…' : 'Save book'),
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      linkController.dispose();
    }
  }

  Future<void> _saveMaterial(LearningProvider provider) async {
    if (_title.text.trim().isEmpty ||
        _grade.text.trim().isEmpty ||
        _chapter.text.trim().isEmpty) {
      _message('Enter a title, grade and chapter.');
      return;
    }
    if (_materialType == 'YouTube Lesson' &&
        !(_content.text.trim().startsWith('https://www.youtube.com/') ||
            _content.text.trim().startsWith('https://youtu.be/'))) {
      _message('Enter a secure YouTube video URL.');
      return;
    }
    final link = _materialLink.text.trim();
    if (_materialType != 'YouTube Lesson' &&
        _content.text.trim().isEmpty &&
        _selectedMaterialFile == null &&
        link.isEmpty &&
        _uploadedFilePath == null) {
      _message(
        'Select a file, paste a PDF / Word / Google Drive link, or add notes.',
      );
      return;
    }
    setState(() => _isSaving = true);
    try {
      final draft = MaterialDraft(
        title: _title.text.trim(),
        type: _materialType,
        subject: _materialSubject,
        grade: _grade.text.trim(),
        chapter: _chapter.text.trim(),
        examYear: _materialType == 'Past Exam' ? _chapter.text.trim() : null,
        content:
            _materialType == 'YouTube Lesson' ? null : _content.text.trim(),
        filePath: _uploadedFilePath,
        videoUrl:
            _materialType == 'YouTube Lesson' ? _content.text.trim() : null,
      );
      final selectedFile = _selectedMaterialFile;
      if (selectedFile != null) {
        await provider.uploadMaterial(
          draft,
          fileName: selectedFile.name,
          bytes: selectedFile.bytes,
          id: _editingMaterialId,
        );
      } else if (link.isNotEmpty) {
        await provider.saveMaterialLink(
          draft,
          url: link,
          id: _editingMaterialId,
        );
      } else {
        await provider.saveMaterial(draft, id: _editingMaterialId);
      }
      if (!mounted) return;
      _cancelMaterialEdit();
      _message('Learning material saved.');
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _selectManagedQuiz(
    LearningProvider provider,
    LearningQuiz quiz,
  ) async {
    setState(() {
      _selectedQuizId = quiz.id;
      _editingQuizQuestionId = null;
      _selectedQuizQuestions = const [];
      _loadingQuizQuestions = true;
      _clearQuizQuestionFields();
    });
    try {
      final questions = await provider.loadLearningQuizQuestions(
        quiz.id,
        includeAnswerKey: true,
      );
      if (mounted) setState(() => _selectedQuizQuestions = questions);
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _loadingQuizQuestions = false);
    }
  }

  Future<void> _editManagedQuiz(
    LearningProvider provider,
    LearningQuiz quiz,
  ) async {
    setState(() {
      _editingQuizId = quiz.id;
      _selectedQuizId = quiz.id;
      _questionSubject = quiz.subject;
      _quizGrade = quiz.grade;
      _quizTitle.text = quiz.title;
      _quizChapter.text = quiz.chapter;
      _quizExamYear = quiz.examYear ?? saamepPastExamYears.first;
      _quizDuration = quiz.durationMinutes;
      _quizPublished = quiz.isPublished;
    });
    await _selectManagedQuiz(provider, quiz);
    if (mounted) await _openManagedQuizDialog(provider, quiz: quiz);
  }

  Future<void> _openManagedQuizDialog(
    LearningProvider provider, {
    LearningQuiz? quiz,
    String examType = 'CHAPTER_QUIZ',
  }) async {
    final selectedType = quiz?.examType ?? examType;
    if (quiz == null) {
      setState(() {
        _editingQuizType = selectedType;
        _editingQuizId = null;
        _selectedQuizId = null;
        _selectedQuizQuestions = const [];
        _editingQuizQuestionId = null;
        _quizTitle.clear();
        _quizChapter.clear();
        _quizExamYear = saamepPastExamYears.first;
        if (selectedType == 'PAST_EXAM') _quizGrade = 8;
        _quizDuration = 10;
        _quizPublished = false;
        _clearQuizQuestionFields();
      });
    } else {
      setState(() {
        _editingQuizType = selectedType;
        _editingQuizId = quiz.id;
        _selectedQuizId = quiz.id;
        _questionSubject = quiz.subject;
        _quizGrade = quiz.grade;
        _quizTitle.text = quiz.title;
        _quizChapter.text = quiz.chapter;
        _quizExamYear = quiz.examYear ?? saamepPastExamYears.first;
        _quizDuration = quiz.durationMinutes;
        _quizPublished = quiz.isPublished;
      });
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(
            selectedType == 'PAST_EXAM'
                ? (quiz == null ? 'Create New Past Exam' : 'Edit Past Exam')
                : (quiz == null ? 'Create New Quiz' : 'Edit Quiz'),
            style: const TextStyle(
              color: Color(0xFF111827),
              fontWeight: FontWeight.w700,
            ),
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _dropdown(
                    label: 'Subject',
                    value: _questionSubject,
                    values: provider.subjects,
                    onChanged: (value) =>
                        setDialogState(() => _questionSubject = value),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    value: _quizGrade,
                    decoration: const InputDecoration(labelText: 'Grade'),
                    items: const [
                      DropdownMenuItem(value: 8, child: Text('Grade 8')),
                    ],
                    onChanged: (grade) {
                      if (grade != null) {
                        setDialogState(() => _quizGrade = grade);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  _textField(_quizTitle, 'Title'),
                  if (selectedType == 'PAST_EXAM') ...[
                    DropdownButtonFormField<String>(
                      value: _quizExamYear,
                      decoration: const InputDecoration(labelText: 'Exam year'),
                      items: saamepPastExamYears
                          .map((year) => DropdownMenuItem(
                                value: year,
                                child: Text(year),
                              ))
                          .toList(),
                      onChanged: (year) {
                        if (year != null) {
                          setDialogState(() => _quizExamYear = year);
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                  ],
                  _textField(
                    _quizChapter,
                    selectedType == 'PAST_EXAM' ? 'Exam focus' : 'Chapter',
                  ),
                  DropdownButtonFormField<int>(
                    value: _quizDuration,
                    decoration: const InputDecoration(
                      labelText: 'Duration (minutes)',
                    ),
                    items: const [5, 10, 15, 30, 60]
                        .map((minutes) => DropdownMenuItem(
                              value: minutes,
                              child: Text('$minutes minutes'),
                            ))
                        .toList(),
                    onChanged: (duration) {
                      if (duration != null) {
                        setDialogState(() => _quizDuration = duration);
                      }
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Published'),
                    value: _quizPublished,
                    onChanged: (published) {
                      setDialogState(() => _quizPublished = published);
                    },
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                _cancelManagedQuizEdit();
                Navigator.pop(dialogContext);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: _isSaving
                  ? null
                  : () => _saveManagedQuiz(provider, dialogContext),
              child: Text(
                selectedType == 'PAST_EXAM'
                    ? (quiz == null ? 'Create Past Exam' : 'Save Past Exam')
                    : (quiz == null ? 'Create quiz' : 'Save quiz'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _saveManagedQuiz(
    LearningProvider provider,
    BuildContext dialogContext,
  ) async {
    if (_quizTitle.text.trim().isEmpty ||
        _quizChapter.text.trim().isEmpty ||
        _quizGrade != 8 ||
        (_editingQuizType == 'PAST_EXAM' &&
            (_quizGrade != 8 ||
                !saamepPastExamYears.contains(_quizExamYear))) ||
        _quizDuration < 1 ||
        _quizDuration > 180) {
      _message('Please fill all required fields');
      return;
    }
    if (_quizPublished && _selectedQuizQuestions.isEmpty) {
      _message('Add at least one question before publishing this quiz.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final saved = await provider.saveLearningQuiz(
        LearningQuizDraft(
          subject: _questionSubject,
          grade: _quizGrade,
          title: _quizTitle.text.trim(),
          chapter: _quizChapter.text.trim(),
          durationMinutes: _quizDuration,
          isPublished: _quizPublished,
          examType: _editingQuizType,
          examYear: _editingQuizType == 'PAST_EXAM' ? _quizExamYear : null,
        ),
        id: _editingQuizId,
      );
      if (!mounted) return;
      setState(() {
        _editingQuizId = null;
        _selectedQuizId = saved.id;
      });
      Navigator.pop(dialogContext);
      await _selectManagedQuiz(provider, saved);
      if (mounted) {
        _message(
          saved.examType == 'PAST_EXAM' ? 'Past Exam saved.' : 'Quiz saved.',
        );
      }
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _cancelManagedQuizEdit() {
    setState(() {
      _editingQuizId = null;
      _quizTitle.clear();
      _quizChapter.clear();
      _quizPublished = false;
      _quizDuration = 10;
    });
  }

  Widget _quizMetadataBadge(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFEFF6FF),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Color(0xFF1F2937),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      );

  Future<void> _deleteManagedQuiz(
    LearningProvider provider,
    LearningQuiz quiz,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete quiz?'),
        content: Text('Delete "${quiz.title}" and all its questions?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await provider.deleteLearningQuiz(quiz.id);
      if (!mounted) return;
      setState(() {
        if (_selectedQuizId == quiz.id) _selectedQuizId = null;
        _editingQuizQuestionId = null;
        _selectedQuizQuestions = const [];
        _clearQuizQuestionFields();
        if (_editingQuizId == quiz.id) {
          _editingQuizId = null;
          _quizTitle.clear();
          _quizChapter.clear();
        }
      });
      _message(
        quiz.examType == 'PAST_EXAM' ? 'Past Exam deleted.' : 'Quiz deleted.',
      );
    } catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  Future<void> _saveManagedQuizQuestion(
    LearningProvider provider,
    LearningQuiz quiz,
  ) async {
    if (_quizPrompt.text.trim().isEmpty ||
        _quizOptions.any((option) => option.text.trim().isEmpty)) {
      _message('Please fill all required fields');
      return;
    }
    setState(() => _isSaving = true);
    try {
      final saved = await provider.saveLearningQuizQuestion(
        quiz.id,
        LearningQuizQuestionDraft(
          prompt: _quizPrompt.text.trim(),
          options: _quizOptions.map((option) => option.text.trim()).toList(),
          correctIndex: _quizCorrectIndex,
          explanation: _quizExplanation.text.trim().isEmpty
              ? null
              : _quizExplanation.text.trim(),
        ),
        id: _editingQuizQuestionId,
      );
      if (!mounted) return;
      setState(() {
        final questions = [..._selectedQuizQuestions];
        final index = questions.indexWhere((item) => item.id == saved.id);
        if (index < 0) {
          questions.add(saved);
        } else {
          questions[index] = saved;
        }
        _selectedQuizQuestions = questions;
        _editingQuizQuestionId = null;
        _clearQuizQuestionFields();
      });
      _message(
        quiz.examType == 'PAST_EXAM'
            ? 'Past Exam question saved.'
            : 'Quiz question saved.',
      );
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Widget _managedQuizQuestionCard(
    LearningProvider provider,
    LearningQuiz quiz,
    LearningQuizQuestion question,
  ) =>
      Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                question.prompt,
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontWeight: FontWeight.w700,
                ),
              ),
              for (var index = 0; index < question.options.length; index++)
                Text(
                  '${String.fromCharCode(65 + index)}. ${question.options[index]}'
                  '${index == question.correctIndex ? ' • Correct answer' : ''}',
                  style: const TextStyle(color: Color(0xFF374151)),
                ),
              if (question.explanation != null &&
                  question.explanation!.isNotEmpty)
                Text(
                  'Explanation: ${question.explanation}',
                  style: const TextStyle(color: Color(0xFF374151)),
                ),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _editingQuizQuestionId = question.id;
                      _quizPrompt.text = question.prompt;
                      _quizCorrectIndex = question.correctIndex ?? 0;
                      _quizExplanation.text = question.explanation ?? '';
                      for (var index = 0;
                          index < _quizOptions.length;
                          index++) {
                        _quizOptions[index].text = question.options[index];
                      }
                    }),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  TextButton.icon(
                    onPressed: () async {
                      try {
                        await provider.deleteLearningQuizQuestion(
                          quiz.id,
                          question.id,
                        );
                        if (!mounted) return;
                        setState(() {
                          _selectedQuizQuestions = _selectedQuizQuestions
                              .where((item) => item.id != question.id)
                              .toList();
                          if (_editingQuizQuestionId == question.id) {
                            _editingQuizQuestionId = null;
                            _clearQuizQuestionFields();
                          }
                        });
                      } catch (error) {
                        if (mounted) _message(_errorText(error));
                      }
                    },
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  void _clearQuizQuestionFields() {
    _quizPrompt.clear();
    _quizExplanation.clear();
    for (final option in _quizOptions) {
      option.clear();
    }
    _quizCorrectIndex = 0;
  }

  Future<void> _saveQuestion(LearningProvider provider) async {
    if (_chapter.text.trim().isEmpty ||
        _prompt.text.trim().isEmpty ||
        _options.any((option) => option.text.trim().isEmpty)) {
      _message('Enter a chapter, question and all four answer options.');
      return;
    }
    setState(() => _isSaving = true);
    try {
      await provider.saveQuestion(
        QuestionDraft(
          subject: _questionSubject,
          grade: _grade.text.trim(),
          chapter: _chapter.text.trim(),
          prompt: _prompt.text.trim(),
          options: _options.map((option) => option.text.trim()).toList(),
          correctIndex: _correctIndex,
          explanation: _explanation.text.trim(),
        ),
        id: _editingQuestionId,
      );
      if (!mounted) return;
      _cancelQuestionEdit();
      _message('Question saved to the shared question bank.');
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  void _editMaterial(LearningMaterial material) {
    setState(() {
      _editingMaterialId = material.id;
      _title.text = material.title;
      _grade.text = material.grade;
      _chapter.text = material.chapter;
      _content.text = material.type == 'YouTube Lesson'
          ? material.videoUrl ?? ''
          : material.content ?? '';
      _materialLink.text =
          material.sourceType == 'link' ? material.fileUrl ?? '' : '';
      _materialSubject = material.subject;
      _materialType = material.type;
      _uploadedFilePath = material.filePath;
      _uploadedFileName = material.filePath?.split('/').last;
    });
  }

  void _editQuestion(LearningQuestion question) {
    if (question.correctIndex == null) {
      _message('The answer key is unavailable for editing this question.');
      return;
    }
    setState(() {
      _editingQuestionId = question.id;
      _questionSubject = question.subject;
      _grade.text = question.grade;
      _chapter.text = question.chapter;
      _prompt.text = question.prompt;
      _explanation.text = question.explanation ?? '';
      _correctIndex = question.correctIndex!;
      for (var index = 0; index < _options.length; index++) {
        _options[index].text =
            index < question.options.length ? question.options[index] : '';
      }
    });
  }

  void _cancelMaterialEdit() {
    setState(() {
      _editingMaterialId = null;
      _title.clear();
      _content.clear();
      _materialLink.clear();
      _uploadedFilePath = null;
      _uploadedFileName = null;
      _selectedMaterialFile = null;
    });
  }

  void _cancelQuestionEdit() {
    setState(() {
      _editingQuestionId = null;
      _prompt.clear();
      _explanation.clear();
      for (final option in _options) {
        option.clear();
      }
      _correctIndex = 0;
    });
  }

  Future<void> _confirmDelete({
    required String title,
    required Future<void> Function() action,
  }) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await action();
      if (mounted) _message('Record deleted.');
    } catch (error) {
      if (mounted) _message(_errorText(error));
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }
}

class _StudyPlanBuilderDialog extends StatefulWidget {
  const _StudyPlanBuilderDialog({
    required this.provider,
    required this.subjects,
    required this.studentUserId,
    required this.studentName,
    required this.grade,
    required this.subject,
    required this.weakChapter,
    required this.score,
    required this.triggerAssessment,
    this.existingPlan,
  });

  final LearningProvider provider;
  final List<String> subjects;
  final String studentUserId;
  final String studentName;
  final int grade;
  final String subject;
  final String weakChapter;
  final double? score;
  final String? triggerAssessment;
  final LearningStudyPlan? existingPlan;

  @override
  State<_StudyPlanBuilderDialog> createState() =>
      _StudyPlanBuilderDialogState();
}

class _StudyPlanBuilderDialogState extends State<_StudyPlanBuilderDialog> {
  late final TextEditingController _weakTopic;
  late final TextEditingController _guidance;
  late List<TextEditingController> _focusFields;
  late final Set<String> _materialIds;
  late final Set<String> _videoIds;
  late final Set<String> _quizIds;
  late String _subject;
  late int _grade;
  late int _duration;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final plan = widget.existingPlan;
    _subject = plan?.subject ?? widget.subject;
    _grade = 8;
    _duration = plan?.durationDays ??
        (widget.score != null && widget.score! < 35 ? 7 : 3);
    _weakTopic = TextEditingController(
      text: plan?.weakTopic.isNotEmpty == true
          ? plan!.weakTopic
          : widget.score == null
              ? widget.weakChapter
              : '${widget.weakChapter} • ${widget.score!.round()}%',
    );
    _guidance = TextEditingController(text: plan?.guidance ?? '');
    _materialIds = {...?plan?.attachedMaterialIds};
    _videoIds = {...?plan?.attachedVideoIds};
    _quizIds = {...?plan?.attachedQuizIds};
    _focusFields = _buildFocusFields(_duration, plan?.days ?? const []);
  }

  List<TextEditingController> _buildFocusFields(
    int duration,
    List<StudyPlanDay> days,
  ) =>
      List.generate(
        duration,
        (index) {
          final phase = _defaultPlanFocus(duration, index);
          final savedFocus =
              index < days.length ? days[index].focus.trim() : '';
          final focus = savedFocus.startsWith('$phase • ')
              ? savedFocus.substring(phase.length + 3)
              : savedFocus;
          return TextEditingController(
            text: focus.isEmpty ? phase : focus,
          );
        },
      );

  String _defaultPlanFocus(int duration, int index) {
    final focuses = duration == 3
        ? const [
            'Concept & Textbook Study',
            'Video Lesson & Guided Notes',
            'Mistake Remediation & Mastery Retake Checkpoint',
          ]
        : const [
            'Concept & Textbook Study • Concept Map',
            'Concept & Textbook Study • Textbook Practice',
            'Video Lesson & Guided Notes • Video Lesson',
            'Video Lesson & Guided Notes • Guided Notes',
            'Mistake Remediation • Mistake Review',
            'Mistake Remediation • Targeted Remediation',
            'Mastery Retake Checkpoint',
          ];
    return focuses[index];
  }

  List<String> _defaultPlanTasks(int duration, int index) {
    if (duration == 3) {
      return switch (index) {
        0 => const [
            'Read and summarize the weak chapter from the textbook',
            'Work through two textbook examples',
          ],
        1 => const [
            'Watch the chapter video lesson',
            'Write guided notes and list one question',
          ],
        _ => const [
            'Review missed questions with Explain This',
            'Retake the chapter quiz and aim for at least 50%',
          ],
      };
    }

    return const [
      [
        'Read the chapter opening and define key terms',
        'Draw a concept map from the textbook',
      ],
      [
        'Study worked examples in the chapter',
        'Solve three end-of-section exercises',
      ],
      [
        'Watch the chapter tutorial',
        'Note the steps used in one example',
      ],
      [
        'Revisit the video and complete guided notes',
        'Summarize the lesson without looking',
      ],
      [
        'Open missed questions and use Explain This',
        'Rewrite the correct reasoning in your own words',
      ],
      [
        'Practice questions from the weakest subtopic',
        'Explain every incorrect answer',
      ],
      [
        'Retake the chapter quiz or past exam',
        'Reach at least 50% and revisit remaining gaps',
      ],
    ][index];
  }

  String _planFocusText(int index) {
    final phase = _defaultPlanFocus(_duration, index);
    final detail = _focusFields[index].text.trim();
    return detail == phase || detail.isEmpty ? phase : '$phase • $detail';
  }

  @override
  void dispose() {
    _weakTopic.dispose();
    _guidance.dispose();
    for (final field in _focusFields) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final materials = widget.provider.materials.where((item) =>
        item.subject == _subject &&
        item.grade == 'Grade $_grade' &&
        item.type != 'Past Exam' &&
        item.videoUrl == null);
    final videos = widget.provider.videos.where(
      (item) => item.subject == _subject && item.grade == _grade,
    );
    final quizzes = widget.provider.quizzes.where(
      (item) =>
          item.subject == _subject && item.grade == _grade && item.isPublished,
    );
    return AlertDialog(
      title: Text(
        widget.existingPlan == null ? 'Create Study Plan' : 'Edit Study Plan',
      ),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.studentName} • Grade $_grade',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              if (widget.score != null) ...[
                const SizedBox(height: 4),
                Text(
                  'Assessment score: ${widget.score!.round()}% • below 50%',
                  style: const TextStyle(color: Color(0xFFB42318)),
                ),
              ],
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                value: _subject,
                decoration: const InputDecoration(labelText: 'Subject'),
                items: widget.subjects
                    .map(
                      (item) => DropdownMenuItem(
                        value: item,
                        child: Text(item),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _subject = value);
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Expanded(
                    child: InputDecorator(
                      decoration: InputDecoration(labelText: 'Grade'),
                      child: Text('Grade 8 • MAU Community School'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      value: _duration,
                      decoration: const InputDecoration(
                        labelText: 'Plan duration',
                      ),
                      items: const [
                        DropdownMenuItem(value: 3, child: Text('3 Days')),
                        DropdownMenuItem(value: 7, child: Text('7 Days')),
                      ],
                      onChanged: (value) {
                        if (value == null || value == _duration) return;
                        final oldFields = _focusFields;
                        setState(() {
                          _duration = value;
                          _focusFields = _buildFocusFields(
                            value,
                            List.generate(
                              oldFields.length,
                              (index) => StudyPlanDay(
                                day: index + 1,
                                chapter: _weakTopic.text.trim(),
                                tasks: const [],
                                focus: oldFields[index].text,
                                completed: widget.existingPlan?.completedDays
                                        .contains(index + 1) ??
                                    false,
                              ),
                            ),
                          );
                        });
                        for (final field in oldFields) {
                          field.dispose();
                        }
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _weakTopic,
                decoration: const InputDecoration(
                  labelText: 'Weak topic / failed chapter',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _guidance,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Teacher guidance note',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Day-by-Day Roadmap',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              for (var index = 0; index < _duration; index++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _focusFields[index],
                    decoration: InputDecoration(
                      labelText: 'Day ${index + 1} revision focus',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              _resourceSelector<LearningMaterial>(
                heading: 'Attach Books / Materials',
                emptyMessage: 'No matching books or materials are available.',
                items: materials,
                idOf: (item) => item.id,
                titleOf: (item) => item.title,
                subtitleOf: (item) => '${item.type} • ${item.chapter}',
                selectedIds: _materialIds,
                onChanged: (id, selected) =>
                    _toggle(_materialIds, id, selected),
              ),
              _resourceSelector<LearningVideo>(
                heading: 'Attach YouTube Video Lessons',
                emptyMessage: 'No matching videos are available.',
                items: videos,
                idOf: (item) => item.id,
                titleOf: (item) => item.title,
                subtitleOf: (item) => '${item.chapter} • Grade ${item.grade}',
                selectedIds: _videoIds,
                onChanged: (id, selected) => _toggle(_videoIds, id, selected),
              ),
              _resourceSelector<LearningQuiz>(
                heading: 'Attach Quiz / Past Exam Retakes',
                emptyMessage:
                    'No published Grade 8 quizzes or past exams are available.',
                items: quizzes,
                idOf: (item) => item.id,
                titleOf: (item) => item.title,
                subtitleOf: (item) =>
                    '${item.chapter} • ${item.durationMinutes} min',
                selectedIds: _quizIds,
                onChanged: (id, selected) => _toggle(_quizIds, id, selected),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.send_outlined),
          label: Text(_saving ? 'Saving…' : 'Send Study Plan'),
        ),
      ],
    );
  }

  Widget _resourceSelector<T>({
    required String heading,
    required String emptyMessage,
    required Iterable<T> items,
    required String Function(T) idOf,
    required String Function(T) titleOf,
    required String Function(T) subtitleOf,
    required Set<String> selectedIds,
    required void Function(String, bool) onChanged,
  }) {
    final values = items.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Divider(height: 24),
        Text(heading, style: const TextStyle(fontWeight: FontWeight.w700)),
        if (values.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(emptyMessage),
          )
        else
          ...values.map((item) {
            final id = idOf(item);
            return CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: selectedIds.contains(id),
              title: Text(titleOf(item)),
              subtitle: Text(subtitleOf(item)),
              onChanged: (value) => onChanged(id, value ?? false),
            );
          }),
      ],
    );
  }

  void _toggle(Set<String> ids, String id, bool selected) {
    setState(() {
      if (selected) {
        ids.add(id);
      } else {
        ids.remove(id);
      }
    });
  }

  Future<void> _save() async {
    final topic = _weakTopic.text.trim();
    if (topic.isEmpty ||
        _focusFields.any((field) => field.text.trim().isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Complete the weak topic and each day focus.')),
      );
      return;
    }
    setState(() => _saving = true);
    final chapters = {
      ...?widget.existingPlan?.weakChapters,
      widget.weakChapter,
    }..removeWhere((item) => item.trim().isEmpty);
    if (chapters.isEmpty) chapters.add(topic);
    final days = List.generate(
      _duration,
      (index) => StudyPlanDay(
        day: index + 1,
        chapter: widget.weakChapter.isEmpty ? topic : widget.weakChapter,
        focus: _planFocusText(index),
        tasks: _defaultPlanTasks(_duration, index),
        completed:
            widget.existingPlan?.completedDays.contains(index + 1) ?? false,
      ),
    );
    try {
      final plan = widget.existingPlan;
      if (plan == null) {
        await widget.provider.assignStudyPlan(
          studentUserId: widget.studentUserId,
          subject: _subject,
          durationDays: _duration,
          weakChapters: chapters.toList(),
          grade: _grade,
          weakTopic: topic,
          roadmapContent: days,
          attachedMaterialIds: _materialIds.toList(),
          attachedVideoIds: _videoIds.toList(),
          attachedQuizIds: _quizIds.toList(),
          guidance: _guidance.text.trim(),
          triggerScore: widget.score,
          triggerAssessment: widget.triggerAssessment,
        );
      } else {
        await widget.provider.updateStudyPlan(
          id: plan.id,
          studentUserId: widget.studentUserId,
          subject: _subject,
          durationDays: _duration,
          weakChapters: chapters.toList(),
          grade: _grade,
          weakTopic: topic,
          roadmapContent: days,
          attachedMaterialIds: _materialIds.toList(),
          attachedVideoIds: _videoIds.toList(),
          attachedQuizIds: _quizIds.toList(),
          guidance: _guidance.text.trim(),
          triggerScore: widget.score,
          triggerAssessment: widget.triggerAssessment,
        );
      }
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_errorText(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _PlannerMetric extends StatelessWidget {
  const _PlannerMetric({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 250,
        child: Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: .1),
                  foregroundColor: color,
                  child: Icon(icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        value,
                        style: const TextStyle(
                          color: Color(0xFF172033),
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(label, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _ParentLearningScreen extends StatefulWidget {
  const _ParentLearningScreen({
    required this.provider,
    required this.selectedTab,
    required this.onSelectTab,
    required this.onLogout,
  });

  final LearningProvider provider;
  final int selectedTab;
  final ValueChanged<int> onSelectTab;
  final Future<void> Function() onLogout;

  @override
  State<_ParentLearningScreen> createState() => _ParentLearningScreenState();
}

class _ParentLearningScreenState extends State<_ParentLearningScreen> {
  final _studentUsername = TextEditingController();
  final Map<String, Future<StudentRegionalResults>> _regionalResults = {};
  bool _sendingRequest = false;
  String? _selectedChildId;

  @override
  void dispose() {
    _studentUsername.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = widget.provider.parentDashboard;
    final children = dashboard?.children ?? const <ParentLinkedChild>[];
    final child = children
            .where((item) => item.studentId == _selectedChildId)
            .firstOrNull ??
        (children.isEmpty ? null : children.first);
    if (child != null && child.studentId != _selectedChildId) {
      _selectedChildId = child.studentId;
    }
    return switch (widget.selectedTab) {
      0 => _childrenTab(dashboard, children),
      1 => _progressTab(dashboard, children, child),
      2 => _studyPlanTab(dashboard, children, child),
      _ => _profileTab(dashboard),
    };
  }

  Widget _childrenTab(
    ParentLearningDashboard? dashboard,
    List<ParentLinkedChild> children,
  ) {
    final requests = dashboard?.linkRequests ?? const <ParentLinkRequest>[];
    final parent = context.watch<AuthProvider>().user;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: 'Your Children',
          subtitle: 'Family learning insights • MAU Community School',
          icon: Icons.family_restroom,
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: Text(context.tr('Parent ID')),
            subtitle: Text(parent?.parentIdCode ??
                parent?.id ??
                context.tr('Not available')),
          ),
        ),
        const SizedBox(height: 12),
        for (final request in requests)
          Card(
            child: ListTile(
              leading: Icon(
                request.status == 'Pending'
                    ? Icons.hourglass_top
                    : Icons.info_outline,
              ),
              title: Text(
                '${request.studentFullName} • ${context.tr(request.status)}',
              ),
              subtitle: Text(
                '@${request.studentUsername} • ${context.tr(request.status == 'Pending' ? 'Awaiting System Admin approval' : 'Request rejected')}',
              ),
            ),
          ),
        if (children.isEmpty)
          _EmptyCard(
            message: context.tr(
                'No approved children are linked yet. Submit a username request below.'),
          ),
        for (final child in children)
          Card(
            clipBehavior: Clip.antiAlias,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        child: Text(_initials(child.fullName)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(child.fullName,
                                style: Theme.of(context).textTheme.titleMedium),
                            Text('@${child.username}'),
                          ],
                        ),
                      ),
                      if (child.atRiskCount > 0)
                        Chip(
                          avatar: const Icon(Icons.warning_amber,
                              color: Color(0xFFB42318), size: 18),
                          label: Text(context.tr('At-Risk')),
                          backgroundColor: Color(0xFFFFE9E7),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('${context.tr('School')}: ${context.tr(child.school)}'),
                  Text(
                    '${context.tr('Grade')}: ${context.tr(_gradeLabel(child.gradeSection))} • '
                    '${context.tr('Section')}: ${context.tr(_sectionLabel(child.gradeSection))}',
                  ),
                  Text(
                    '${context.tr('Gender')}: ${context.tr(child.gender ?? 'Not provided')}',
                  ),
                  const SizedBox(height: 8),
                  _parentMetric(
                    context.tr('Readiness'),
                    child.overallAverage == null
                        ? context.tr('Not Started')
                        : '${child.overallAverage!.round()}%',
                    Icons.insights,
                  ),
                  if (child.atRiskCount > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        '${context.tr('At-Risk Alert')} (< ${dashboard?.atRiskThreshold ?? 50}%) • '
                        '${child.atRiskCount} ${context.tr(child.atRiskCount == 1 ? 'assessment' : 'assessments')}',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: () {
                          setState(() => _selectedChildId = child.studentId);
                          widget.onSelectTab(1);
                        },
                        icon: const Icon(Icons.analytics_outlined),
                        label: Text(context.tr('View Progress')),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          setState(() => _selectedChildId = child.studentId);
                          widget.onSelectTab(2);
                        },
                        icon: const Icon(Icons.calendar_month_outlined),
                        label: Text(context.tr('Study Plan')),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('+ Link Child by Username'),
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(context.tr(
                    'Requests remain pending until System Admin approval.')),
                FilledButton.icon(
                  onPressed: _sendingRequest ? null : _showLinkChildDialog,
                  icon: _sendingRequest
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.link),
                  label: Text(context.tr('Link Child by Username')),
                ),
              ],
            ),
          ),
        ),
        if (widget.provider.errorMessage != null)
          _InlineError(message: widget.provider.errorMessage!),
      ],
    );
  }

  Widget _progressTab(
    ParentLearningDashboard? dashboard,
    List<ParentLinkedChild> children,
    ParentLinkedChild? child,
  ) {
    if (dashboard == null || child == null) {
      return ListView(
        padding: const EdgeInsets.all(20),
        children: [
          _WelcomeCard(
            title: context.tr('Progress'),
            subtitle: context.tr(
              'Link an approved child to view read-only insights.',
            ),
            icon: Icons.family_restroom,
          ),
        ],
      );
    }
    final threshold = dashboard.atRiskThreshold;
    final details = dashboard.childData[child.studentId];
    final attempts = details?.attempts ?? const <QuizAttempt>[];
    final performance =
        details?.performance ?? const <StudentChapterPerformance>[];
    final atRiskPerformance =
        performance.where((item) => item.percentage < threshold).toList();
    final atRiskAttempts =
        attempts.where((item) => item.percentage < threshold).toList();
    final average = attempts.isEmpty
        ? 0
        : attempts.fold<int>(0, (sum, item) => sum + item.percentage) ~/
            attempts.length;
    final excellent = attempts.where((item) => item.percentage >= 80).length;
    final good = attempts
        .where((item) => item.percentage >= threshold && item.percentage < 80)
        .length;
    final startedSubjects = widget.provider.subjects.where((subject) =>
        attempts.any((attempt) => attempt.subject == subject) ||
        performance.any((item) => item.subject == subject));
    final weakSubjects = startedSubjects
        .where((subject) =>
            _parentSubjectAverage(subject, attempts, performance) < threshold)
        .toList(growable: false);
    return ListView(padding: const EdgeInsets.all(20), children: [
      _parentChildSwitcher(children, child),
      _WelcomeCard(
        title: '${child.fullName} • ${context.tr('Progress')}',
        subtitle:
            '@${child.username} • ${context.tr(_gradeLabel(child.gradeSection))}',
        icon: Icons.family_restroom,
      ),
      Card(
        color: Theme.of(context).colorScheme.secondaryContainer,
        child: ListTile(
          leading: const Icon(Icons.visibility_outlined),
          title: Text(context.tr('View-Only Mode')),
          subtitle: Text(context.tr(
            'Parents can monitor progress only; quizzes and edits are disabled',
          )),
        ),
      ),
      if (child.gradeSection?.contains('8') == true)
        FutureBuilder<StudentRegionalResults>(
          future: _regionalResults.putIfAbsent(
            child.studentId,
            () => widget.provider.loadParentRegionalResults(child.studentId),
          ),
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return Card(
                child: ListTile(
                  leading: const Icon(Icons.workspace_premium_outlined),
                  title: Text(context.tr('Official Regional Results')),
                  subtitle: Text(context.tr('Loading published results...')),
                  trailing: const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            }
            if (snapshot.hasError) {
              return Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: ListTile(
                  leading: const Icon(Icons.error_outline),
                  title: Text(context.tr('Official Regional Results')),
                  subtitle: Text(
                    '${context.tr('Could not load official results:')} '
                    '${snapshot.error}',
                  ),
                ),
              );
            }
            final results = snapshot.data ?? const StudentRegionalResults();
            return Card(
              key: const ValueKey('parent-official-regional-result'),
              child: ExpansionTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: Text(context.tr('Official Regional Results')),
                subtitle: Text(
                  '${context.tr('Published results')} • '
                  '${results.published.length}',
                ),
                children: [
                  if (results.published.isEmpty)
                    ListTile(
                      title: Text(context.tr('No published result')),
                    ),
                  for (final year in saamepRegionalExamYears)
                    for (final result in results.forYear(year))
                      ListTile(
                        dense: true,
                        title: Text(
                          '${context.localizedSubject(result.subject)} • '
                          '${AppLocalizations.of(context).examYear(result.examYear)}',
                        ),
                        subtitle: Text(
                          '${result.score.toStringAsFixed(0)}/'
                          '${result.totalQuestions.toStringAsFixed(0)} • '
                          '${context.tr('Published')}',
                        ),
                        trailing: Text(
                          '${result.percentage.toStringAsFixed(1)}%',
                        ),
                      ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(context.tr('View-Only Mode')),
                  ),
                ],
              ),
            );
          },
        ),
      const SizedBox(height: 12),
      Wrap(spacing: 10, runSpacing: 10, children: [
        _parentMetric(
          context.tr('Overall Readiness'),
          attempts.isEmpty ? context.tr('Not Started') : '$average%',
          Icons.insights,
        ),
        _parentMetric(
            context.tr('Attempts'), '${attempts.length}', Icons.assignment),
        _parentMetric(
            context.tr('Excellent'), '$excellent', Icons.emoji_events),
        _parentMetric(context.tr('Good'), '$good', Icons.trending_up),
        _parentMetric(
            context.tr('At-Risk'), '${atRiskAttempts.length}', Icons.warning),
      ]),
      if (atRiskPerformance.isNotEmpty || atRiskAttempts.isNotEmpty) ...[
        const SizedBox(height: 12),
        Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                    '${context.tr('At-Risk')} (< $threshold%) • ${context.tr('Support Alert')}',
                    style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w700)),
                for (final item in atRiskPerformance)
                  Text(
                      '${context.localizedSubject(item.subject)} • ${context.localizedContent(item.chapter)}: '
                      '${item.percentage.toStringAsFixed(0)}%'),
                if (atRiskPerformance.isEmpty)
                  Text(
                    '${atRiskAttempts.length} ${context.tr('recent low-scoring attempts.')}',
                  ),
              ],
            ),
          ),
        ),
      ],
      const SizedBox(height: 14),
      _SectionHeading(
        title: '6-Subject Mastery Map',
        subtitle: 'Mastery is calculated from saved results and performance.',
      ),
      for (final subject in widget.provider.subjects)
        _MasteryProgress(
          subject: subject,
          percentage: _parentSubjectAverage(subject, attempts, performance),
          started: attempts.any((item) => item.subject == subject) ||
              performance.any((item) => item.subject == subject),
          threshold: threshold,
        ),
      _SectionHeading(
        title: 'Chapter Mastery Map',
        subtitle: 'Expand a subject to review chapter results.',
      ),
      for (final subject in widget.provider.subjects)
        ExpansionTile(
          title: Text(context.localizedSubject(subject)),
          subtitle: Text(
            performance.where((item) => item.subject == subject).isEmpty
                ? context.tr('Not Started')
                : '${performance.where((item) => item.subject == subject).length} ${context.tr('chapters assessed')}',
          ),
          children: [
            for (final item
                in performance.where((item) => item.subject == subject))
              ListTile(
                dense: true,
                title: Text(context.localizedContent(item.chapter)),
                subtitle: Text(context.tr(item.masteryLevel)),
                trailing: _ScoreBadge(
                  score: item.percentage.round(),
                  threshold: threshold,
                ),
              ),
            if (performance.where((item) => item.subject == subject).isEmpty)
              ListTile(title: Text(context.tr('No chapter results yet.'))),
          ],
        ),
      Card(
        child: ListTile(
          leading: const Icon(Icons.home_outlined),
          title: Text(context.tr('Home Support Summary')),
          subtitle: Text(
            weakSubjects.isEmpty
                ? context
                    .tr('No subjects currently need extra support at home.')
                : '${context.tr('Provide extra practice in')}: ${weakSubjects.map(context.localizedSubject).join(', ')}',
          ),
        ),
      ),
      const SizedBox(height: 14),
      _SectionHeading(
        title: 'Recent Quiz & Exam Attempts',
        subtitle: '${attempts.length} ${context.tr('saved attempts')}',
      ),
      if (attempts.isEmpty)
        _EmptyCard(
            message: context.tr('No completed assessments are available.'))
      else
        ...attempts.map((attempt) => Card(
              child: ListTile(
                title: Text(
                    '${context.tr(attempt.examType == 'PAST_EXAM' ? 'Exam' : 'Quiz')}'
                    ' • ${context.localizedSubject(attempt.subject)} • ${context.localizedContent(attempt.assessment, attempt.assessmentAm)}'),
                subtitle: Text(
                    '${attempt.score}/${attempt.total} ${context.tr('of')} ${attempt.total} ${context.tr('correct')} • ${_dateLabel(attempt.completedAt)}'),
                trailing: _ScoreBadge(
                    score: attempt.percentage, threshold: threshold),
              ),
            )),
    ]);
  }

  Widget _studyPlanTab(
    ParentLearningDashboard? dashboard,
    List<ParentLinkedChild> children,
    ParentLinkedChild? child,
  ) {
    if (dashboard == null || child == null) {
      return Center(
        child: _EmptyCard(
          message: context.tr('Link an approved child to view plans.'),
        ),
      );
    }
    final childData = dashboard.childData[child.studentId];
    final plans = childData?.studyPlans ?? const <LearningStudyPlan>[];
    final resources =
        childData?.attachedResources ?? const <ParentStudyPlanResource>[];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _parentChildSwitcher(children, child),
        _SectionHeading(
          title: '${child.fullName} • ${context.tr('Study Plans')}',
          subtitle: 'Read-only adaptive roadmaps and completion progress.',
        ),
        if (plans.isEmpty)
          _EmptyCard(
            message: context.tr(
              'No teacher-assigned study plans are available yet.',
            ),
          )
        else
          ...plans.map((plan) => _ParentStudyPlanCard(
                plan: plan,
                resources: resources,
              )),
      ],
    );
  }

  Widget _parentChildSwitcher(
    List<ParentLinkedChild> children,
    ParentLinkedChild selected,
  ) {
    if (children.length < 2) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: DropdownButtonFormField<String>(
        key: ValueKey('parent-child-${selected.studentId}'),
        initialValue: selected.studentId,
        decoration: InputDecoration(labelText: context.tr('Selected child')),
        items: children
            .map((item) => DropdownMenuItem(
                  value: item.studentId,
                  child: Text(item.fullName),
                ))
            .toList(),
        onChanged: (value) => setState(() => _selectedChildId = value),
      ),
    );
  }

  Widget _profileTab(ParentLearningDashboard? dashboard) {
    final parent = context.watch<AuthProvider>().user;
    final appearance = context.watch<AppearanceProvider>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: parent?.fullName ?? context.tr('Parent Profile'),
          subtitle:
              '${context.tr('Parent Profile')} • ${context.tr(parent?.school ?? 'MAU Community School')}',
          icon: Icons.person_outline,
        ),
        Card(
          child: Column(children: [
            ListTile(
                leading: const Icon(Icons.alternate_email),
                title: Text(context.tr('Username')),
                subtitle: Text(parent?.username ?? '')),
            ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: Text(context.tr('Parent ID')),
                subtitle: Text(parent?.parentIdCode ?? parent?.id ?? '')),
            ListTile(
                leading: const Icon(Icons.family_restroom),
                title: Text(context.tr('Relation')),
                subtitle: Text(context.tr(parent?.relation ?? 'Not set'))),
            ListTile(
                leading: const Icon(Icons.verified_user_outlined),
                title: Text(context.tr('Role & Status')),
                subtitle:
                    Text('${context.tr('Parent')} • ${context.tr('Active')}')),
            ListTile(
                leading: const Icon(Icons.location_city_outlined),
                title: Text(context.tr('School')),
                subtitle: Text(context.tr('MAU Community School'))),
            ListTile(
                leading: const Icon(Icons.people_alt_outlined),
                title: Text(context.tr('Linked children')),
                subtitle: Text('${dashboard?.children.length ?? 0}')),
          ]),
        ),
        OutlinedButton.icon(
          onPressed: _editParentProfile,
          icon: const Icon(Icons.edit_outlined),
          label: Text(context.tr('Edit Profile')),
        ),
        Card(
          child: Column(children: [
            ListTile(
              leading: const Icon(Icons.help_outline),
              title: Text(context.tr('Security Question & Answer')),
              subtitle: Text(context.tr('Saved answers are never displayed.')),
              onTap: _editParentSecurityQuestion,
            ),
            ListTile(
              leading: const Icon(Icons.lock_outline),
              title: Text(context.tr('Change Password')),
              onTap: _changeParentPassword,
            ),
          ]),
        ),
        SwitchListTile(
          title: Text(context.tr('Dark Mode')),
          secondary: const Icon(Icons.dark_mode_outlined),
          value: appearance.darkMode,
          onChanged: (value) =>
              unawaited(appearance.setDarkMode(value).catchError((error) {
            if (mounted) _message(_errorText(error));
          })),
        ),
        SwitchListTile(
          title: Text(context.tr('High-Contrast Mode')),
          secondary: const Icon(Icons.contrast_outlined),
          value: appearance.highContrast,
          onChanged: (value) =>
              unawaited(appearance.setHighContrast(value).catchError((error) {
            if (mounted) _message(_errorText(error));
          })),
        ),
        FilledButton.icon(
          onPressed: () => unawaited(widget.onLogout()),
          icon: const Icon(Icons.logout),
          label: Text(context.tr('Logout')),
        ),
      ],
    );
  }

  Future<void> _editParentProfile() async {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    final name = TextEditingController(text: user?.fullName ?? '');
    final relation = TextEditingController(text: user?.relation ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.tr('Edit Parent Profile')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: name,
              decoration:
                  InputDecoration(labelText: dialogContext.tr('Full Name'))),
          TextField(
              controller: relation,
              decoration:
                  InputDecoration(labelText: dialogContext.tr('Relation'))),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(dialogContext.tr('Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(dialogContext.tr('Save'))),
        ],
      ),
    );
    if (saved == true && mounted) {
      final success = await auth.updateParentProfile(
          fullName: name.text, relation: relation.text);
      if (mounted)
        _message(success
            ? context.tr('Profile updated.')
            : context.tr(auth.errorMessage ?? 'Profile update failed.'));
    }
    name.dispose();
    relation.dispose();
  }

  Future<void> _editParentSecurityQuestion() async {
    var question = AuthProvider.securityQuestions.first;
    final answer = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(context.tr('Security Question & Answer')),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            DropdownButtonFormField<String>(
              initialValue: question,
              items: AuthProvider.securityQuestions
                  .map((item) => DropdownMenuItem(
                        value: item,
                        child: Text(context.tr(item)),
                      ))
                  .toList(),
              onChanged: (value) =>
                  setDialogState(() => question = value ?? question),
            ),
            TextField(
                controller: answer,
                obscureText: true,
                decoration: InputDecoration(
                    labelText: context.tr('New security answer'))),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(context.tr('Cancel'))),
            FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(context.tr('Save'))),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      final auth = context.read<AuthProvider>();
      final success = await auth.updateParentSecurityQuestion(
          securityQuestion: question, securityAnswer: answer.text);
      if (mounted)
        _message(success
            ? context.tr('Recovery question updated.')
            : context.tr(auth.errorMessage ?? 'Update failed.'));
    }
    answer.dispose();
  }

  Future<void> _changeParentPassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirm = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.tr('Change Password')),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: current,
              obscureText: true,
              decoration: InputDecoration(
                  labelText: dialogContext.tr('Current password'))),
          TextField(
              controller: next,
              obscureText: true,
              decoration:
                  InputDecoration(labelText: dialogContext.tr('New password'))),
          TextField(
              controller: confirm,
              obscureText: true,
              decoration: InputDecoration(
                  labelText: dialogContext.tr('Confirm password'))),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(dialogContext.tr('Cancel'))),
          FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(dialogContext.tr('Update'))),
        ],
      ),
    );
    if (saved == true && mounted) {
      if (next.text.length < 12 || next.text != confirm.text) {
        _message(context
            .tr('New passwords must match and be at least 12 characters.'));
      } else {
        final auth = context.read<AuthProvider>();
        final success = await auth.changeParentPassword(
            currentPassword: current.text, newPassword: next.text);
        if (mounted)
          _message(success
              ? context.tr('Password updated.')
              : context.tr(auth.errorMessage ?? 'Password update failed.'));
      }
    }
    current.dispose();
    next.dispose();
    confirm.dispose();
  }

  Widget _parentMetric(String label, String value, IconData icon) => SizedBox(
        width: (MediaQuery.sizeOf(context).width - 56) / 2,
        child: Card(
          child: ListTile(
            leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
            title: Text(value,
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      );

  String _initials(String value) => value
      .trim()
      .split(RegExp(r'\s+'))
      .where((part) => part.isNotEmpty)
      .take(2)
      .map((part) => part[0].toUpperCase())
      .join();

  String _gradeLabel(String? value) {
    final match = RegExp(r'\d+').firstMatch(value ?? '');
    return match == null ? 'Grade not set' : 'Grade ${match.group(0)}';
  }

  String _sectionLabel(String? value) {
    final match = RegExp(r'(?:section\s*)?([A-Z])$', caseSensitive: false)
        .firstMatch(value?.trim() ?? '');
    return match?.group(1)?.toUpperCase() ?? 'Not provided';
  }

  int _parentSubjectAverage(
    String subject,
    List<QuizAttempt> attempts,
    List<StudentChapterPerformance> performance,
  ) {
    final subjectPerformance =
        performance.where((item) => item.subject == subject).toList();
    if (subjectPerformance.isNotEmpty) {
      return (subjectPerformance.fold<double>(
                  0, (sum, item) => sum + item.percentage) /
              subjectPerformance.length)
          .round();
    }
    final subjectAttempts =
        attempts.where((attempt) => attempt.subject == subject).toList();
    if (subjectAttempts.isEmpty) return 0;
    return subjectAttempts.fold<int>(0, (sum, item) => sum + item.percentage) ~/
        subjectAttempts.length;
  }

  Future<void> _requestLink() async {
    final username =
        _studentUsername.text.trim().replaceFirst(RegExp(r'^@'), '');
    if (username.isEmpty) {
      _message(context.tr('Enter the student username.'));
      return;
    }

    setState(() => _sendingRequest = true);
    try {
      await widget.provider.requestParentLink(username);
      if (!mounted) return;
      _studentUsername.clear();
      await widget.provider.refresh();
      if (mounted)
        _message(
            context.tr('Link request sent. Pending System Admin approval.'));
    } catch (error) {
      if (mounted) _message(_errorText(error));
    } finally {
      if (mounted) setState(() => _sendingRequest = false);
    }
  }

  Future<void> _showLinkChildDialog() async {
    final requested = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.tr('Link Child by Username')),
        content: TextField(
          controller: _studentUsername,
          autofocus: true,
          decoration: InputDecoration(
            labelText: dialogContext.tr('Student username'),
            prefixText: '@',
          ),
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => Navigator.pop(dialogContext, true),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.tr('Send request')),
          ),
        ],
      ),
    );
    if (requested == true && mounted) await _requestLink();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: Icon(icon, color: Theme.of(context).colorScheme.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr(title),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(context.tr(subtitle)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(title),
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 3),
                    Text(context.tr(subtitle!)),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      );
}

class _MaterialTile extends StatelessWidget {
  const _MaterialTile({required this.material, required this.onOpen});

  final LearningMaterial material;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          onTap: onOpen,
          leading: const CircleAvatar(
            child: Icon(Icons.picture_as_pdf_outlined),
          ),
          title: Text(material.title),
          subtitle: Text('${material.chapter} • ${material.type}'),
          trailing: const Icon(Icons.open_in_new),
        ),
      );
}

class _StudentBookTile extends StatefulWidget {
  const _StudentBookTile({
    required this.material,
    required this.onOpen,
    required this.onDownload,
    required this.onToggleOffline,
    required this.isOffline,
  });

  final LearningMaterial material;
  final VoidCallback onOpen;
  final Future<void> Function() onDownload;
  final Future<void> Function() onToggleOffline;
  final Future<bool> Function() isOffline;

  @override
  State<_StudentBookTile> createState() => _StudentBookTileState();
}

class _StudentBookTileState extends State<_StudentBookTile> {
  bool _savedOffline = false;
  bool _updatingOffline = false;
  bool _downloading = false;
  String? _offlineStatusError;

  @override
  void initState() {
    super.initState();
    _refreshOfflineStatus();
  }

  Future<void> _refreshOfflineStatus() async {
    try {
      final saved = await widget.isOffline();
      if (mounted) setState(() => _savedOffline = saved);
    } catch (error) {
      if (mounted) setState(() => _offlineStatusError = error.toString());
    }
  }

  String get _badge {
    final type = widget.material.materialType ?? widget.material.type;
    if (widget.material.fileFormat == 'pdf') return 'PDF';
    if (widget.material.fileFormat == 'docx') return 'DOCX';
    if (type.toLowerCase().contains('textbook')) return 'TEXTBOOK';
    if (type.toLowerCase().contains('docx')) return 'DOCX';
    if (type.toLowerCase().contains('pdf')) return 'PDF';
    return 'TEXT';
  }

  @override
  Widget build(BuildContext context) {
    final material = widget.material;
    final progress = material.progressPercent.clamp(0, 100).toDouble();
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('student-book-card-${material.id}'),
        onTap: widget.onOpen,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    child: Icon(
                      _badge == 'PDF'
                          ? Icons.picture_as_pdf_outlined
                          : Icons.menu_book_outlined,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          material.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${material.chapter} • ${material.authorOrSource ?? material.type}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(_badge),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(material.fileSizeLabel ??
                      (material.fileSize == null
                          ? 'Available in app'
                          : '${(material.fileSize! / (1024 * 1024)).toStringAsFixed(1)} MB')),
                  if (_savedOffline)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(Icons.offline_pin, size: 16),
                      label: Text(context.tr('Saved Offline')),
                    ),
                  if (_offlineStatusError != null)
                    Text(
                      'Offline status unavailable: $_offlineStatusError',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: progress / 100),
              const SizedBox(height: 4),
              Text('${progress.toStringAsFixed(0)}% read'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    key: ValueKey('student-book-open-${material.id}'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: widget.onOpen,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(progress > 0 ? 'Continue' : 'Open / Read'),
                  ),
                  OutlinedButton.icon(
                    key: ValueKey('student-book-offline-${material.id}'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: _updatingOffline
                        ? null
                        : () async {
                            setState(() => _updatingOffline = true);
                            try {
                              await widget.onToggleOffline();
                              await _refreshOfflineStatus();
                            } finally {
                              if (mounted) {
                                setState(() => _updatingOffline = false);
                              }
                            }
                          },
                    icon: _updatingOffline
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(_savedOffline
                            ? Icons.delete_outline
                            : Icons.download_outlined),
                    label: Text(
                      _savedOffline ? 'Remove Offline' : 'Save Offline',
                    ),
                  ),
                  OutlinedButton.icon(
                    key: ValueKey('student-book-download-${material.id}'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: _downloading
                        ? null
                        : () async {
                            setState(() => _downloading = true);
                            try {
                              await widget.onDownload();
                            } finally {
                              if (mounted) {
                                setState(() => _downloading = false);
                              }
                            }
                          },
                    icon: _downloading
                        ? const SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.file_download_outlined),
                    label: Text(
                      material.fileFormat?.toLowerCase() == 'docx'
                          ? context.tr('Download DOCX')
                          : context.tr('Download PDF'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudentMetricCard extends StatelessWidget {
  const _StudentMetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 220,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon,
                    size: 28, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value,
                          style: Theme.of(context).textTheme.titleLarge),
                      Text(context.tr(label)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _AnalyticsScore {
  const _AnalyticsScore({
    required this.label,
    required this.score,
    required this.attempts,
    this.subject,
  });

  final String label;
  final String? subject;
  final double score;
  final int attempts;

  String get status => attempts == 0
      ? 'Not Started'
      : score >= 80
          ? 'Excellent'
          : score >= 50
              ? 'Good'
              : 'At-Risk';

  Color get color => attempts == 0
      ? const Color(0xFF98A2B3)
      : score >= 80
          ? const Color(0xFF15803D)
          : score >= 50
              ? const Color(0xFFD97706)
              : const Color(0xFFDC2626);
}

class _ReadinessMetricCard extends StatelessWidget {
  const _ReadinessMetricCard({required this.score, required this.attempts});

  final double score;
  final int attempts;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                height: 56,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: (score / 100).clamp(0, 1).toDouble(),
                      color: _analyticsStatusColor(score, attempts),
                      backgroundColor: const Color(0xFFE5E7EB),
                      strokeWidth: 6,
                    ),
                    Text('${score.round()}%',
                        style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  context.tr('Ministry Exam Readiness'),
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              if (attempts == 0)
                Text(
                  context.tr('No past exams'),
                  style: const TextStyle(fontSize: 11),
                ),
            ],
          ),
        ),
      );
}

class _AnalyticsChartCard extends StatelessWidget {
  const _AnalyticsChartCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr(title),
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      )),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      );
}

class _AnalyticsBar extends StatelessWidget {
  const _AnalyticsBar({required this.score});

  final _AnalyticsScore score;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: Text(score.label,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: (score.score / 100).clamp(0, 1).toDouble(),
                  color: score.color,
                  backgroundColor: const Color(0xFFE5E7EB),
                  minHeight: 10,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text('${score.score.round()}%'),
          ],
        ),
      );
}

class _MasteryDistribution extends StatelessWidget {
  const _MasteryDistribution({
    required this.excellent,
    required this.good,
    required this.atRisk,
  });

  final int excellent;
  final int good;
  final int atRisk;

  @override
  Widget build(BuildContext context) {
    final total = excellent + good + atRisk;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _distributionLabel('Excellent', excellent, const Color(0xFF15803D)),
            _distributionLabel('Good', good, const Color(0xFFD97706)),
            _distributionLabel('At-Risk', atRisk, const Color(0xFFDC2626)),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Row(
            children: [
              if (total == 0)
                Expanded(
                  child: Container(
                    height: 12,
                    color: const Color(0xFFE5E7EB),
                  ),
                )
              else ...[
                if (excellent > 0)
                  Expanded(
                    flex: excellent,
                    child: Container(
                      height: 12,
                      color: const Color(0xFF15803D),
                    ),
                  ),
                if (good > 0)
                  Expanded(
                    flex: good,
                    child: Container(
                      height: 12,
                      color: const Color(0xFFD97706),
                    ),
                  ),
                if (atRisk > 0)
                  Expanded(
                    flex: atRisk,
                    child: Container(
                      height: 12,
                      color: const Color(0xFFDC2626),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _distributionLabel(String label, int count, Color color) => Expanded(
        child: Text(
          '$label $count',
          style: TextStyle(color: color, fontSize: 12),
        ),
      );
}

class _ScoreTrend extends StatelessWidget {
  const _ScoreTrend({required this.values});

  final List<double> values;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Recent score trajectory'),
          const SizedBox(height: 6),
          SizedBox(
            height: 72,
            width: double.infinity,
            child: CustomPaint(
              key: const ValueKey('student-analytics-score-trend'),
              painter: _ScoreTrendPainter(
                values,
                Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          if (values.isEmpty) const Text('No completed assessments yet.'),
        ],
      );
}

class _ScoreTrendPainter extends CustomPainter {
  const _ScoreTrendPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final axis = Paint()
      ..color = const Color(0xFFE5E7EB)
      ..strokeWidth = 1;
    canvas.drawLine(
        Offset(0, size.height - 1), Offset(size.width, size.height - 1), axis);
    if (values.isEmpty) return;
    final line = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final points = <Offset>[];
    for (var index = 0; index < values.length; index++) {
      final x = values.length == 1
          ? size.width / 2
          : size.width * index / (values.length - 1);
      final y = size.height - (values[index].clamp(0, 100) / 100 * size.height);
      points.add(Offset(x, y));
    }
    if (points.length == 1) {
      canvas.drawCircle(points.single, 4, Paint()..color = color);
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, line);
    for (final point in points) {
      canvas.drawCircle(point, 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _ScoreTrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

class _SubjectMasteryTile extends StatelessWidget {
  const _SubjectMasteryTile({
    required this.subject,
    required this.score,
    required this.attemptCount,
    required this.chapters,
  });

  final String subject;
  final double score;
  final int attemptCount;
  final List<_AnalyticsScore> chapters;

  @override
  Widget build(BuildContext context) {
    final color = _analyticsStatusColor(score, attemptCount);
    final status = _analyticsStatus(score, attemptCount);
    return Card(
      child: ExpansionTile(
        key: ValueKey('mastery-subject-$subject'),
        title: Text(context.localizedSubject(subject),
            style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(
            value: (score / 100).clamp(0, 1).toDouble(),
            color: color,
            backgroundColor: const Color(0xFFE5E7EB),
          ),
        ),
        trailing: _AnalyticsStatusPill(status: status, color: color),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          if (chapters.isEmpty)
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text('No chapters attempted yet.'),
              ),
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final chapter in chapters)
                  Chip(
                    avatar: Icon(
                      chapter.score < 50
                          ? Icons.warning_amber_rounded
                          : Icons.check_circle_outline,
                      color: chapter.color,
                      size: 18,
                    ),
                    label: Text(
                      '${chapter.label} · ${chapter.score}% · ${chapter.status}',
                    ),
                    backgroundColor: chapter.color.withValues(alpha: 0.1),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _AnalyticsStatusPill extends StatelessWidget {
  const _AnalyticsStatusPill({required this.status, required this.color});

  final String status;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(maxWidth: 120),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Text(
          status,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              color: color, fontWeight: FontWeight.w700, fontSize: 11),
        ),
      );
}

class _AnalyticsAttemptCard extends StatelessWidget {
  const _AnalyticsAttemptCard({
    required this.attempt,
    required this.onReview,
    required this.onStudyPlan,
  });

  final QuizAttempt attempt;
  final VoidCallback onReview;
  final VoidCallback? onStudyPlan;

  @override
  Widget build(BuildContext context) {
    final status = _analyticsStatus(attempt.percentage, 1);
    final color = _analyticsStatusColor(attempt.percentage, 1);
    final isPastExam = attempt.examType == 'PAST_EXAM';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(context.localizedSubject(attempt.subject),
                    style: Theme.of(context).textTheme.titleMedium),
                Chip(
                  label: Text(isPastExam ? 'Past Exam' : 'Quiz'),
                  visualDensity: VisualDensity.compact,
                ),
                _AnalyticsStatusPill(status: status, color: color),
              ],
            ),
            const SizedBox(height: 4),
            Text(attempt.assessment),
            Text(
              '${attempt.score}/${attempt.total} • ${attempt.percentage}% • '
              '${_dateLabel(attempt.completedAt)}',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onReview,
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: const Text('Review & Explain'),
                ),
                if (onStudyPlan != null)
                  FilledButton.tonalIcon(
                    onPressed: onStudyPlan,
                    icon: const Icon(Icons.event_note_outlined, size: 18),
                    label: const Text('Study Plan'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _analyticsStatus(num score, int attempts) => attempts == 0
    ? 'Not Started'
    : score >= 80
        ? 'Excellent'
        : score >= 50
            ? 'Good'
            : 'At-Risk';

Color _analyticsStatusColor(num score, int attempts) => attempts == 0
    ? const Color(0xFF98A2B3)
    : score >= 80
        ? const Color(0xFF15803D)
        : score >= 50
            ? const Color(0xFFD97706)
            : const Color(0xFFDC2626);

class _MasteryProgress extends StatelessWidget {
  const _MasteryProgress({
    required this.subject,
    required this.percentage,
    required this.started,
    required this.threshold,
  });

  final String subject;
  final int percentage;
  final bool started;
  final int threshold;

  @override
  Widget build(BuildContext context) {
    final color = !started
        ? Theme.of(context).colorScheme.outline
        : percentage < threshold
            ? Theme.of(context).colorScheme.error
            : percentage < 80
                ? const Color(0xFFD97706)
                : const Color(0xFF16803C);
    final status = !started
        ? context.tr('Not Started')
        : percentage < threshold
            ? context.tr('At-Risk')
            : percentage < 80
                ? context.tr('Good')
                : context.tr('Excellent');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(context.localizedSubject(subject))),
              Text(
                started ? '$percentage% • $status' : '0% • $status',
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: started ? percentage / 100 : 0,
              minHeight: 8,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _StudentStudyPlanCard extends StatefulWidget {
  const _StudentStudyPlanCard({
    required this.plan,
    required this.provider,
    required this.attempts,
    required this.onOpenMaterial,
    required this.onWatchVideo,
    required this.onOpenQuiz,
    required this.onReviewAttempt,
  });

  final LearningStudyPlan plan;
  final LearningProvider provider;
  final List<QuizAttempt> attempts;
  final Future<void> Function(LearningMaterial) onOpenMaterial;
  final Future<void> Function(LearningVideo) onWatchVideo;
  final Future<void> Function(LearningQuiz) onOpenQuiz;
  final Future<void> Function(QuizAttempt) onReviewAttempt;

  @override
  State<_StudentStudyPlanCard> createState() => _StudentStudyPlanCardState();
}

class _StudentStudyPlanCardState extends State<_StudentStudyPlanCard> {
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;
    final completed = {
      ...plan.completedDays,
      ...plan.days.where((day) => day.completed).map((day) => day.day),
    };
    final chapters = plan.weakChapters.toSet();
    final chapterBooks = widget.provider.materials.where((item) =>
        item.subject == plan.subject &&
        item.grade == 'Grade 8' &&
        chapters.contains(item.chapter) &&
        item.videoUrl == null &&
        item.type != 'Past Exam' &&
        item.type != 'past_exam');
    final attachedBooks = widget.provider.materials.where((item) =>
        plan.attachedMaterialIds.contains(item.id) &&
        item.videoUrl == null &&
        item.type != 'Past Exam' &&
        item.type != 'past_exam');
    final books =
        (attachedBooks.isNotEmpty ? attachedBooks : chapterBooks).toList();
    final chapterVideos = widget.provider.videos.where((item) =>
        item.subject == plan.subject &&
        item.grade == 8 &&
        chapters.contains(item.chapter));
    final attachedVideos = widget.provider.videos
        .where((item) => plan.attachedVideoIds.contains(item.id));
    final videos =
        (attachedVideos.isNotEmpty ? attachedVideos : chapterVideos).toList();
    final chapterQuizzes = widget.provider.quizzes.where((item) =>
        item.subject == plan.subject &&
        item.grade == 8 &&
        item.isPublished &&
        chapters.contains(item.chapter));
    final attachedQuizzes = widget.provider.quizzes
        .where((item) => plan.attachedQuizIds.contains(item.id));
    final quizzes =
        (attachedQuizzes.isNotEmpty ? attachedQuizzes : chapterQuizzes)
            .toList();
    final sortedAttempts = widget.attempts
        .where((attempt) => attempt.subject == plan.subject)
        .toList()
      ..sort((left, right) => right.completedAt.compareTo(left.completedAt));
    final reviewAttempt = sortedAttempts
            .where((attempt) => attempt.review.any(
                  (item) => chapters.contains(item.chapter),
                ))
            .firstOrNull ??
        sortedAttempts.firstOrNull;
    final progress = plan.durationDays == 0
        ? 0.0
        : (plan.completedDayCount / plan.durationDays)
            .clamp(0.0, 1.0)
            .toDouble();
    return Card(
      color: Colors.white,
      child: ExpansionTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFEAF2FF),
          child: Icon(Icons.auto_awesome_outlined, color: Color(0xFF175CD3)),
        ),
        title: Text(
          '${plan.durationDays}-day ${plan.subject} study plan',
          style: const TextStyle(
            color: Color(0xFF172033),
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(plan.isCompleted ? 'Completed ✓' : 'In progress'),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Chip(
                      label: Text(
                        plan.assignedBy == plan.studentUserId &&
                                plan.teacherId == null
                            ? 'Auto-Generated (<50%)'
                            : 'Assigned by Teacher',
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                    if (plan.triggerScore != null)
                      Chip(
                        label: Text(
                          'Triggered by ${plan.triggerScore!.round()}% in '
                          '${plan.triggerAssessment ?? plan.subject}',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
                if (plan.guidance.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text('Teacher guidance: ${plan.guidance}'),
                ],
                const SizedBox(height: 10),
                Text(
                  '${plan.completedDayCount} / ${plan.durationDays} days • '
                  '${(progress * 100).round()}%',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: progress),
              ],
            ),
          ),
          for (final day in plan.days)
            Card(
              margin: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CheckboxListTile(
                      value: completed.contains(day.day) || day.completed,
                      title: Text('Day ${day.day} • ${day.chapter}'),
                      subtitle: Text(
                        [
                          if (day.focus.isNotEmpty) day.focus,
                          ...day.tasks,
                        ].join(' · '),
                      ),
                      onChanged: _saving
                          ? null
                          : (value) => _toggleDay(day.day, value ?? false),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 12, bottom: 8),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: _dayActions(
                          day,
                          books,
                          videos,
                          reviewAttempt,
                          quizzes,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _dayActions(
    StudyPlanDay day,
    List<LearningMaterial> books,
    List<LearningVideo> videos,
    QuizAttempt? reviewAttempt,
    List<LearningQuiz> quizzes,
  ) {
    final chapterStudy = day.day <= (widget.plan.durationDays == 3 ? 1 : 2);
    final videoStudy = widget.plan.durationDays == 3
        ? day.day == 2
        : day.day == 3 || day.day == 4;
    final reviewStudy = widget.plan.durationDays == 3
        ? day.day == 3
        : day.day == 5 || day.day == 6;
    final retake = day.day == widget.plan.durationDays;
    return [
      if (chapterStudy && books.isNotEmpty)
        OutlinedButton.icon(
          onPressed: () => widget.onOpenMaterial(books.first),
          icon: const Icon(Icons.menu_book_outlined, size: 18),
          label: const Text('Open Book'),
        ),
      if (videoStudy && videos.isNotEmpty)
        OutlinedButton.icon(
          onPressed: () => widget.onWatchVideo(videos.first),
          icon: const Icon(Icons.play_circle_outline, size: 18),
          label: const Text('Watch Video'),
        ),
      if (reviewStudy && reviewAttempt != null)
        OutlinedButton.icon(
          onPressed: () => widget.onReviewAttempt(reviewAttempt),
          icon: const Icon(Icons.rate_review_outlined, size: 18),
          label: const Text('Review & Explain'),
        ),
      if (retake && quizzes.isNotEmpty)
        FilledButton.tonalIcon(
          onPressed: () => widget.onOpenQuiz(quizzes.first),
          icon: const Icon(Icons.replay_outlined, size: 18),
          label: Text(quizzes.first.examType == 'PAST_EXAM'
              ? 'Retake Past Exam'
              : 'Retake Quiz'),
        ),
    ];
  }

  Future<void> _toggleDay(int day, bool value) async {
    final completed = widget.plan.completedDays.toSet();
    if (value) {
      completed.add(day);
    } else {
      completed.remove(day);
    }
    setState(() => _saving = true);
    try {
      await widget.provider.updateStudyPlanProgress(
        id: widget.plan.id,
        completedDays: completed.toList()..sort(),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_errorText(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}

class _ParentStudyPlanCard extends StatelessWidget {
  const _ParentStudyPlanCard({
    required this.plan,
    required this.resources,
  });

  final LearningStudyPlan plan;
  final List<ParentStudyPlanResource> resources;

  @override
  Widget build(BuildContext context) {
    final attachedIds = {
      ...plan.attachedMaterialIds,
      ...plan.attachedVideoIds,
    };
    final attached = resources
        .where((resource) => attachedIds.contains(resource.id))
        .toList(growable: false);
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.auto_awesome_outlined),
        title: Text(
          '${context.tr('Study Plan')} • ${plan.durationDays} ${context.tr('days')}'
          '${plan.isCompleted ? ' • ${context.tr('Completed')}' : ''}',
        ),
        subtitle: Text(
          '${context.tr('Weak topic')}: ${plan.weakTopic.isEmpty ? plan.weakChapters.join(', ') : plan.weakTopic}'
          ' • ${plan.completedDayCount}/${plan.durationDays} ${context.tr('days')} • '
          '${(plan.completedDayCount * 100 / plan.durationDays).round()}%',
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LinearProgressIndicator(
              value: plan.durationDays == 0
                  ? 0
                  : (plan.completedDayCount / plan.durationDays)
                      .clamp(0.0, 1.0)
                      .toDouble(),
            ),
          ),
          ListTile(
            dense: true,
            title: Text(
              plan.assignedBy == plan.studentUserId && plan.teacherId == null
                  ? context.tr('Auto-Generated (<50%)')
                  : context.tr('Assigned by Teacher'),
            ),
            subtitle: plan.triggerScore == null
                ? null
                : Text(
                    '${context.tr('Triggered by')} ${plan.triggerScore!.round()}% ${context.tr('in')} '
                    '${plan.triggerAssessment ?? context.localizedSubject(plan.subject)}',
                  ),
          ),
          if (plan.guidance.trim().isNotEmpty)
            ListTile(
              dense: true,
              title: Text(context.tr('Teacher guidance')),
              subtitle: Text(plan.guidance),
            ),
          for (final day in plan.days)
            ListTile(
              dense: true,
              leading: Icon(
                day.completed || plan.completedDays.contains(day.day)
                    ? Icons.check_circle
                    : Icons.circle_outlined,
              ),
              title: Text(
                '${context.tr('Day')} ${day.day} • ${context.localizedContent(day.chapter)}',
              ),
              subtitle: Text(
                [
                  if (day.focus.isNotEmpty) day.focus,
                  ...day.tasks,
                ].join(' · '),
              ),
            ),
          if (attached.isNotEmpty)
            ListTile(
              leading: Icon(Icons.menu_book_outlined),
              title: Text(context.tr('Attached Books & Videos')),
            ),
          for (final resource in attached)
            ListTile(
              dense: true,
              leading: Icon(
                resource.kind.toLowerCase().contains('youtube')
                    ? Icons.play_circle_outline
                    : Icons.menu_book_outlined,
              ),
              title: Text(context.localizedContent(resource.title)),
              subtitle: Text(
                '${context.tr(resource.kind)} • ${context.localizedSubject(resource.subject)} • ${context.localizedContent(resource.chapter)}',
              ),
            ),
          if (plan.attachedQuizIds.isNotEmpty)
            ListTile(
              dense: true,
              leading: const Icon(Icons.quiz_outlined),
              title: Text(
                '${plan.attachedQuizIds.length} ${context.tr('attached practice quizzes')}',
              ),
            ),
        ],
      ),
    );
  }
}

class _StudyPlanCard extends StatelessWidget {
  const _StudyPlanCard({required this.plan});

  final LearningStudyPlan? plan;

  @override
  Widget build(BuildContext context) {
    if (plan == null) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.auto_awesome_outlined),
          title: Text('Adaptive Study Plan'),
          subtitle: Text(
            'Your low score has been recorded. Review weak chapters and retry the practice quiz.',
          ),
        ),
      );
    }
    return Card(
      child: ExpansionTile(
        leading: const Icon(Icons.auto_awesome_outlined),
        title: Text('${plan!.durationDays}-day ${plan!.subject} study plan'),
        subtitle: Text(
          'Focus: ${plan!.weakTopic.isEmpty ? plan!.weakChapters.join(', ') : plan!.weakTopic}'
          ' • ${plan!.completedDayCount}/${plan!.durationDays} days completed'
          ' • ${plan!.attachedMaterialIds.length + plan!.attachedVideoIds.length + plan!.attachedQuizIds.length} resources',
        ),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: LinearProgressIndicator(
              value: plan!.durationDays == 0
                  ? 0
                  : (plan!.completedDayCount / plan!.durationDays)
                      .clamp(0.0, 1.0)
                      .toDouble(),
            ),
          ),
          for (final day in plan!.days)
            ListTile(
              dense: true,
              leading: Icon(
                day.completed || plan!.completedDays.contains(day.day)
                    ? Icons.check_circle
                    : Icons.circle_outlined,
              ),
              title: Text('Day ${day.day} • ${day.chapter}'),
              subtitle: Text(
                [
                  if (day.focus.isNotEmpty) day.focus,
                  ...day.tasks,
                ].join(' · '),
              ),
            ),
        ],
      ),
    );
  }
}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({required this.score, required this.threshold});

  final int score;
  final int threshold;

  @override
  Widget build(BuildContext context) {
    final atRisk = score < threshold;
    final color = atRisk
        ? const Color(0xFFFF7582)
        : score >= 80
            ? const Color(0xFF34D399)
            : const Color(0xFFF59E0B);
    return _StatusBadge(label: '$score%', color: color);
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Text(context.tr(message)),
        ),
      );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.surfaceContainerHigh,
        child: ListTile(
          leading: Icon(
            Icons.error_outline,
            color: Theme.of(context).colorScheme.error,
          ),
          title: Text(context.tr(message)),
        ),
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_outlined, size: 42),
              const SizedBox(height: 12),
              Text(context.tr(message), textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(context.tr('Try again')),
              ),
            ],
          ),
        ),
      );
}

double _averageScore(List<QuizAttempt> attempts, String subject) {
  final scores = attempts.where((item) => item.subject == subject).toList();
  if (scores.isEmpty) return 0.0;
  return scores.map((item) => item.percentage).reduce((a, b) => a + b) /
      scores.length;
}

double _meanScore(Iterable<num> values) {
  final scores = values.toList(growable: false);
  if (scores.isEmpty) return 0;
  return scores.reduce((left, right) => left + right) / scores.length;
}

int? _gradeFromSection(String? value) {
  final match = RegExp(r'\b8\b').firstMatch(value ?? '');
  return match == null ? null : int.tryParse(match.group(1)!);
}

String _dateLabel(DateTime date) => '${date.month}/${date.day}/${date.year}';

String _errorText(Object error) {
  final value = error.toString();
  final index = value.indexOf(': ');
  return index < 0 ? value : value.substring(index + 2);
}
