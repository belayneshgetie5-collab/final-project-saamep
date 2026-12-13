import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/localization/app_localizations.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/files/file_download_helper.dart';
import '../../../core/files/structured_book_pdf.dart';
import '../../../core/learning/grade8_subjects.dart';
import '../../../core/video/youtube_video.dart';
import '../../../core/theme/appearance_provider.dart';
import '../../../core/widgets/subject_summary_pill.dart';
import '../../../core/widgets/dashboard_chrome.dart';
import '../../auth/domain/entities/auth_user_entity.dart';
import '../../auth/domain/failures/auth_failures.dart';
import '../../auth/presentation/navigation/user_role_presentation.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../data/demo_persistence.dart';
import '../domain/demo_entities.dart';
import '../../learning/presentation/external_launcher.dart';
import '../../learning/domain/learning_entities.dart';
import '../../learning/presentation/exam_taking_screen.dart';
import '../../learning/presentation/material_file_picker.dart';
import '../../learning/presentation/material_file_opener.dart';
import '../../learning/presentation/regional_mock_exam_portal.dart';
import '../../learning/presentation/student_book_reader.dart';
import '../../learning/presentation/student_subject_tile.dart';
import '../../learning/presentation/youtube_video_player.dart';
import 'providers/demo_provider.dart';

String _demoGrade(String? value) {
  if (value == null) return '';
  final match = RegExp(
    r'\b(grade|year)\s*([1-9]\d*)\b',
    caseSensitive: false,
  ).firstMatch(value);
  if (match == null) return value.trim().toLowerCase();
  final grade = int.parse(match.group(2)!);
  if (!AppConstants.gradeLevels.contains(grade)) return '';
  return 'Grade $grade';
}

Future<bool> _openDemoMaterial(DemoMaterial material) async {
  if (material.fileStorageKey case final storageKey?) {
    final bytes = await readDemoBookFile(storageKey);
    if (bytes == null) return false;
    return openMaterialFileBytes(
      fileName: material.fileName ?? 'learning-material.pdf',
      bytes: bytes,
    );
  }
  if (material.fileDataBase64 case final encoded?) {
    return openMaterialFileBytes(
      fileName: material.fileName ?? 'learning-material.pdf',
      bytes: base64Decode(encoded),
    );
  }
  if (material.sourceType == 'link') {
    return openExternalUrl(material.content);
  }
  return false;
}

bool _isDemoVideoMaterial(DemoMaterial material) =>
    _isDemoVideoKind(material) &&
    extractYouTubeVideoId(material.content) != null;

bool _isDemoVideoKind(DemoMaterial material) =>
    material.kind == 'Video URL' ||
    material.kind.toLowerCase().contains('youtube');

String _localizedDemoResultTitle(
  BuildContext context,
  DemoProvider? repository,
  DemoQuizResult result, {
  String? fallback,
}) {
  final quiz = repository == null
      ? null
      : repository.quizzes
          .followedBy(repository.pastExams)
          .where((item) => item.id == result.quizId)
          .firstOrNull;
  final title = result.quizTitle ?? quiz?.title ?? fallback ?? result.subject;
  return context.localizedContent(
    title,
    quiz?.title == title ? quiz?.titleAm : null,
  );
}

String _demoBookType(DemoMaterial material) {
  if (material.materialType != null) return material.materialType!;
  final kind = material.kind.toLowerCase();
  if (kind.contains('textbook')) return 'textbook';
  if (kind.contains('recommendation') || kind.contains('reference')) {
    return 'recommendation';
  }
  if (kind.contains('pdf')) return 'pdf_note';
  if (kind.contains('word') || kind.contains('docx')) return 'word_note';
  return 'pdf_note';
}

LearningMaterial _learningMaterialFromDemo(
  BuildContext context,
  DemoMaterial material,
  DemoMaterialProgress? progress,
) {
  final type = _demoBookType(material);
  final gradeLevel = int.tryParse(
    RegExp(r'\d+').firstMatch(material.grade)?.group(0) ?? '',
  );
  return LearningMaterial(
    id: material.id,
    materialId: material.id,
    title: context.localizedContent(material.title, material.titleAm),
    type: switch (type) {
      'textbook' => 'Textbook',
      'recommendation' => 'Reference Book',
      'pdf_note' => 'PDF Notes',
      _ => 'Reference Book',
    },
    subject: context.localizedSubject(canonicalSaamepSubject(material.subject)),
    grade: context.tr(material.grade),
    chapter: context.localizedContent(material.chapter, material.chapterAm),
    examYear: material.examYear,
    content: material.sourceType == 'link'
        ? null
        : context.localizedContent(material.content, material.contentAm),
    filePath: material.fileStorageKey ??
        (material.fileDataBase64 == null ? null : 'demo-inline-file'),
    fileUrl: material.sourceType == 'link' ? material.content : null,
    fileName: material.fileName,
    bookCategory: switch (type) {
      'textbook' => 'textbook',
      'recommendation' => 'recommendation',
      _ => 'notes',
    },
    sourceType: material.sourceType,
    videoUrl: null,
    createdBy: 'demo',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
    gradeLevel: gradeLevel == 8 ? 8 : null,
    authorOrSource:
        material.authorOrSource ?? 'MAU Community School Curriculum Team',
    materialType: type,
    fileFormat: material.fileFormat ??
        (material.fileName?.toLowerCase().endsWith('.docx') ?? false
            ? 'docx'
            : type == 'pdf_note'
                ? 'pdf'
                : 'text'),
    contentJson: material.contentJson,
    fileSizeLabel: context.tr(material.fileSizeLabel ??
        (material.hasFile ? 'Available offline' : 'Available in app')),
    isPublished: material.isPublished,
    progressPercent: progress?.progressPercent ?? 0,
    lastChapterIndex: progress?.lastChapterIndex ?? 0,
    isCompleted: progress?.isCompleted ?? false,
    lastReadAt: progress?.lastReadAt,
  );
}

Future<void> _showDemoVideoPlayer(
  BuildContext context,
  DemoMaterial material,
) =>
    showYoutubeVideoPlayer(
      context,
      videoUrl: material.content,
      title: context.localizedContent(material.title, material.titleAm),
    );

class DemoActorDashboard extends StatelessWidget {
  const DemoActorDashboard({super.key, required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<DemoProvider?>();
    final user = context.watch<AuthProvider>().user;
    if (repository == null || user == null) {
      return Scaffold(
        body: Center(child: Text(context.tr('Demo session unavailable.'))),
      );
    }

    if (role == UserRole.teacher) return const _TeacherDashboard();
    if (role == UserRole.student) return _StudentDashboard(user: user);
    if (role == UserRole.parent) {
      return _ParentDashboard(username: user.username);
    }

    return Scaffold(
      appBar: DashboardChromeHeader(
        title: '${context.tr(role.label)} ${context.tr('Dashboard')}',
        sections: const [],
        selectedIndex: 0,
        onSectionSelected: (_) {},
        onSignOut: () async {
          try {
            await context.read<AuthProvider>().logout();
          } on AuthFailure catch (failure) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(failure.message)),
              );
            }
          } finally {
            if (context.mounted) {
              Navigator.of(context).pushNamedAndRemoveUntil(
                '/login',
                (route) => false,
              );
            }
          }
        },
      ),
      body: DashboardChromeBody(
        child: SafeArea(
          child: switch (role) {
            UserRole.student => const SizedBox.shrink(),
            UserRole.teacher => const SizedBox.shrink(),
            UserRole.parent => const SizedBox.shrink(),
            UserRole.admin => _AdminDashboard(username: user.username),
          },
        ),
      ),
      bottomNavigationBar: const DashboardChromeFooter(),
    );
  }
}

class _StudentDashboard extends StatefulWidget {
  const _StudentDashboard({required this.user});

  final AuthUserEntity user;

  @override
  State<_StudentDashboard> createState() => _StudentDashboardState();
}

class _StudentDashboardState extends State<_StudentDashboard> {
  String _subject = 'Mathematics';
  int _selectedTab = 0;
  bool _showSubjectDetail = false;
  int _workspaceTab = 0;
  String _pastExamYear = 'All Years';
  String _booksFilter = 'All';
  String _booksSearch = '';
  bool _offlineMode = false;
  String _analyticsFilter = 'All Assessments';
  String? _studyPlanFocusSubject;
  bool _showCompletedStudyPlans = false;
  final ScrollController _workspaceScrollController = ScrollController();

  void _openSubject(String subject) {
    setState(() {
      _subject = subject;
      _selectedTab = 0;
      _showSubjectDetail = true;
      _workspaceTab = 0;
      _pastExamYear = 'All Years';
      _booksSearch = '';
      _booksFilter = 'All';
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _workspaceScrollController.hasClients) {
        _workspaceScrollController.jumpTo(0);
      }
    });
  }

  @override
  void dispose() {
    _workspaceScrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<DemoProvider?>();
    if (repository == null) {
      return Center(child: Text(context.tr('Demo learning data unavailable.')));
    }
    final username = widget.user.username;
    final account = repository.accounts
        .firstWhere((item) => item.user.username == username);
    final assignedGrade =
        account.gradeVerified ? _demoGrade(account.gradeSection) : '';
    final subjects = repository.subjects.isEmpty
        ? saamepGrade8Subjects
        : repository.subjects;
    final selectedSubject =
        subjects.contains(_subject) ? _subject : subjects.first;
    final results = repository.resultsFor(username);
    final studyPlans = repository.plansFor(username);
    final latestSubjectResult = _latestResult(results, selectedSubject);
    final materials = repository.materials
        .where((item) =>
            canonicalSaamepSubject(item.subject) == selectedSubject &&
            _demoGrade(item.grade) == assignedGrade &&
            item.kind != 'Past Exam' &&
            !_isDemoVideoKind(item))
        .toList();
    final theme = Theme.of(context);
    final appearance = context.watch<AppearanceProvider?>();
    final dark = appearance?.darkMode ?? theme.brightness == Brightness.dark;
    const blue = Color(0xFF059669);
    return Theme(
      data: theme.copyWith(
        brightness: dark ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor:
            dark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
        colorScheme: theme.colorScheme.copyWith(
          brightness: dark ? Brightness.dark : Brightness.light,
          primary: blue,
          onPrimary: Colors.white,
          secondary: const Color(0xFF65A30D),
          surface: dark ? const Color(0xFF1E293B) : Colors.white,
          surfaceContainerLowest:
              dark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA),
        ),
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: const Color(0xFF2468F2),
          foregroundColor: Colors.white,
          elevation: 0,
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        cardTheme: theme.cardTheme.copyWith(
          color: dark ? const Color(0xFF1E293B) : Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: theme.filledButtonTheme.style?.copyWith(
            minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          ),
        ),
        navigationBarTheme: theme.navigationBarTheme.copyWith(
          backgroundColor: Colors.white,
          indicatorColor: const Color(0xFFE3F2FD),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          iconTheme: const WidgetStatePropertyAll(
            IconThemeData(color: Colors.grey),
          ),
          labelTextStyle: const WidgetStatePropertyAll(
            TextStyle(color: Colors.grey, fontSize: 12),
          ),
        ),
      ),
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: const Color(0xFF1976D2),
          foregroundColor: Colors.white,
          elevation: 0,
          title: const Text(
            'SAAMEP',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          leading: Builder(
            builder: (context) => IconButton(
              tooltip: context.tr('Open student navigation'),
              onPressed: () => Scaffold.of(context).openDrawer(),
              icon: const Icon(Icons.menu_rounded),
            ),
          ),
          actions: [
            IconButton(
              tooltip: context.tr('Offline demo data saved on this device'),
              onPressed: null,
              icon: const Icon(Icons.cloud_off_outlined),
            ),
            IconButton(
              tooltip: context.tr('Profile'),
              onPressed: () => setState(() => _selectedTab = 3),
              icon: const Icon(Icons.person_outline),
            ),
            IconButton(
              tooltip: context.tr('Refresh'),
              onPressed: () {
                repository.refresh();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.tr('Dashboard refreshed.'))),
                );
              },
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: context.tr('Logout'),
              onPressed: () => unawaited(_logoutStudent(context)),
              icon: const Icon(Icons.logout_rounded),
            ),
          ],
        ),
        body: DashboardChromeBody(
          child: SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: KeyedSubtree(
                key: ValueKey(_selectedTab),
                child: switch (_selectedTab) {
                  0 => _showSubjectDetail
                      ? _buildSubjectDetail(
                          repository,
                          selectedSubject,
                          assignedGrade,
                          account.gradeVerified,
                          materials,
                          results,
                          latestSubjectResult,
                        )
                      : _buildSubjectGrid(
                          repository,
                          subjects,
                          assignedGrade,
                        ),
                  1 => _buildAnalytics(
                      repository,
                      subjects,
                      results,
                      username,
                    ),
                  2 => _buildStudyPlans(
                      repository,
                      studyPlans,
                      latestSubjectResult,
                    ),
                  3 => _buildProfile(account, assignedGrade),
                  _ => _buildSettings(),
                },
              ),
            ),
          ),
        ),
        drawer: Drawer(
          child: SafeArea(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                DrawerHeader(
                  decoration: const BoxDecoration(color: blue),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.school_outlined,
                            color: Colors.white, size: 32),
                        const SizedBox(height: 6),
                        Text(
                          context.tr('SAAMEP'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${widget.user.fullName} • ${account.gradeSection ?? context.tr('Student')}',
                          style: const TextStyle(color: Colors.white),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.menu_book_outlined),
                  title: Text(context.tr('Subjects')),
                  selected: _selectedTab == 0,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() {
                      _selectedTab = 0;
                      _showSubjectDetail = false;
                    });
                  },
                ),
                for (final subject in subjects)
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(context.localizedSubject(subject)),
                    selected: _selectedTab == 0 && selectedSubject == subject,
                    onTap: () {
                      Navigator.pop(context);
                      _openSubject(subject);
                    },
                  ),
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.insights_outlined),
                  title: Text(context.tr('Analytics')),
                  selected: _selectedTab == 1,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedTab = 1);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.event_note_outlined),
                  title: Text(context.tr('Study Plan')),
                  selected: _selectedTab == 2,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedTab = 2);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.person_outline),
                  title: Text(context.tr('Profile')),
                  selected: _selectedTab == 3,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedTab = 3);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.settings_outlined),
                  title: Text(context.tr('Settings')),
                  selected: _selectedTab == 4,
                  onTap: () {
                    Navigator.pop(context);
                    setState(() => _selectedTab = 4);
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(context.tr('Logout / Switch Account')),
                  onTap: () {
                    Navigator.pop(context);
                    unawaited(_logoutStudent(context));
                  },
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Color(0xFFE2E8F0)),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Color(0x140F172A),
                    blurRadius: 10,
                    offset: Offset(0, -3),
                  ),
                ],
              ),
              child: NavigationBarTheme(
                data: NavigationBarThemeData(
                  backgroundColor: Colors.white,
                  indicatorColor: const Color(0xFFE3F2FD),
                  elevation: 0,
                  labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
                  iconTheme: WidgetStateProperty.resolveWith(
                    (states) => IconThemeData(
                      color: states.contains(WidgetState.selected)
                          ? const Color(0xFF1976D2)
                          : Colors.grey,
                    ),
                  ),
                  labelTextStyle: WidgetStateProperty.resolveWith(
                    (states) => TextStyle(
                      color: states.contains(WidgetState.selected)
                          ? const Color(0xFF1976D2)
                          : Colors.grey,
                      fontSize: 12,
                      fontWeight: states.contains(WidgetState.selected)
                          ? FontWeight.w700
                          : FontWeight.w500,
                    ),
                  ),
                ),
                child: NavigationBar(
                  selectedIndex: _selectedTab,
                  onDestinationSelected: _selectDashboardTab,
                  destinations: [
                    NavigationDestination(
                      icon: const Icon(Icons.menu_book_outlined),
                      label: context.tr('Subjects'),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.analytics_outlined),
                      label: context.tr('Analytics'),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: context.tr('Study Plan'),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.person_outline),
                      label: context.tr('Profile'),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.settings_outlined),
                      label: context.tr('Settings'),
                    ),
                  ],
                ),
              ),
            ),
            const DashboardChromeFooter(),
          ],
        ),
      ),
    );
  }

  void _selectDashboardTab(int index) {
    setState(() {
      _selectedTab = index;
      if (index == 0) _showSubjectDetail = false;
    });
  }

  Widget _buildSubjectGrid(
    DemoProvider repository,
    List<String> subjects,
    String assignedGrade,
  ) =>
      LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 650 ? 3 : 2;
          return CustomScrollView(
            primary: false,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverGrid(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final subject = subjects[index];
                      final quizCount = repository.quizzes
                          .where((quiz) =>
                              quiz.isPublished &&
                              canonicalSaamepSubject(quiz.subject) == subject &&
                              _demoGrade(quiz.grade) == assignedGrade)
                          .length;
                      final bookCount = repository.materials
                          .where((material) =>
                              canonicalSaamepSubject(material.subject) ==
                                  subject &&
                              _demoGrade(material.grade) == assignedGrade &&
                              material.isPublished &&
                              material.kind != 'Past Exam' &&
                              !_isDemoVideoKind(material))
                          .length;
                      final videoCount = repository.materials
                          .where((material) =>
                              _isDemoVideoMaterial(material) &&
                              canonicalSaamepSubject(material.subject) ==
                                  subject &&
                              _demoGrade(material.grade) == assignedGrade &&
                              material.isPublished)
                          .length;
                      return StudentSubjectTile(
                        subject: subject,
                        quizCount: quizCount,
                        bookCount: bookCount,
                        videoCount: videoCount,
                        onTap: () => _openSubject(subject),
                      );
                    },
                    childCount: subjects.length,
                  ),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    mainAxisExtent: 142,
                  ),
                ),
              ),
            ],
          );
        },
      );

  Widget _assessmentLaunchCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required VoidCallback onStart,
    Color? color,
    String actionLabel = 'Start',
  }) {
    final width = MediaQuery.sizeOf(context).width - 32;
    return SizedBox(
      width: width,
      child: Card(
        color: color,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final details = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              );
              final leading = CircleAvatar(child: Icon(icon));
              final action = FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(120, 44),
                ),
                onPressed: onStart,
                child: Text(actionLabel),
              );

              if (constraints.maxWidth < 360) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        leading,
                        const SizedBox(width: 12),
                        Expanded(child: details),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: action,
                    ),
                  ],
                );
              }

              return Row(
                children: [
                  leading,
                  const SizedBox(width: 12),
                  Expanded(child: details),
                  const SizedBox(width: 8),
                  action,
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSubjectDetail(
    DemoProvider repository,
    String subject,
    String assignedGrade,
    bool gradeVerified,
    List<DemoMaterial> materials,
    List<DemoQuizResult> results,
    DemoQuizResult? latestResult,
  ) {
    final videos = repository.materials
        .where((material) =>
            _isDemoVideoMaterial(material) &&
            canonicalSaamepSubject(material.subject) == subject &&
            _demoGrade(material.grade) == assignedGrade)
        .toList(growable: false);
    final pastExamPapers = repository.materials
        .where((material) =>
            ['Past Exam', 'past_exam'].contains(material.kind) &&
            _demoGrade(material.grade) == 'Grade 8' &&
            saamepPastExamYears
                .contains(material.examYear ?? material.chapter) &&
            canonicalSaamepSubject(material.subject) == subject &&
            _demoGrade(material.grade) == assignedGrade)
        .toList();
    final visiblePastExamPapers = pastExamPapers
        .where((paper) =>
            _pastExamYear == 'All Years' ||
            (paper.examYear ?? paper.chapter) == _pastExamYear)
        .toList(growable: false);
    final availableQuizzes = repository.quizzes
        .where((quiz) =>
            quiz.isPublished &&
            canonicalSaamepSubject(quiz.subject) == subject &&
            _demoGrade(quiz.grade) == assignedGrade)
        .toList()
      ..sort((first, second) => first.title.compareTo(second.title));
    final availablePastExams = repository.pastExams
        .where((exam) =>
            exam.isPublished &&
            AppConstants.gradeLevel(exam.grade) == 8 &&
            saamepPastExamYears.contains(exam.examYear) &&
            canonicalSaamepSubject(exam.subject) == subject &&
            _demoGrade(exam.grade) == assignedGrade)
        .toList()
      ..sort((first, second) => first.title.compareTo(second.title));
    final visiblePastExams = availablePastExams
        .where((exam) =>
            _pastExamYear == 'All Years' || exam.examYear == _pastExamYear)
        .toList(growable: false);
    final visibleExamCount =
        visiblePastExams.length + visiblePastExamPapers.length;
    final examCount = visibleExamCount;
    final subjectResults = results
        .where((result) => canonicalSaamepSubject(result.subject) == subject)
        .toList()
      ..sort(
        (first, second) => second.completedAt.compareTo(first.completedAt),
      );
    final books = materials
        .where((material) =>
            !_isDemoVideoMaterial(material) && material.kind != 'Past Exam')
        .toList(growable: false);
    final booksCount = books.length;
    return ListView(
      controller: _workspaceScrollController,
      padding: const EdgeInsets.all(16),
      children: [
        TextButton.icon(
          key: const ValueKey('demo-student-subject-back'),
          onPressed: () => setState(() => _showSubjectDetail = false),
          icon: const Icon(Icons.arrow_back),
          label: Text(context.tr('All subjects')),
          style: TextButton.styleFrom(alignment: Alignment.centerLeft),
        ),
        Card(
          color: const Color(0xFFEAF4EF),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    CircleAvatar(
                      backgroundColor: const Color(0xFF2468F2),
                      foregroundColor: Colors.white,
                      child: Icon(_demoSubjectIcon(subject)),
                    ),
                    Text(
                      context.localizedSubject(subject),
                      style: Theme.of(context)
                          .textTheme
                          .headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Chip(
                      avatar: const Icon(Icons.school_outlined, size: 18),
                      label: Text(
                          '${context.tr(assignedGrade)} • ${context.tr('MAU Community School')}'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    SubjectSummaryPill(
                      key: const ValueKey('subject-summary-pill-0'),
                      icon: Icons.menu_book_outlined,
                      label: '$booksCount ${context.tr('Books')}',
                      selected: _workspaceTab == 0,
                      onTap: () => setState(() => _workspaceTab = 0),
                    ),
                    SubjectSummaryPill(
                      key: const ValueKey('subject-summary-pill-1'),
                      icon: Icons.timer_outlined,
                      label:
                          '${availableQuizzes.length} ${context.tr('Quizzes')}',
                      selected: _workspaceTab == 1,
                      onTap: () => setState(() => _workspaceTab = 1),
                    ),
                    SubjectSummaryPill(
                      key: const ValueKey('subject-summary-pill-2'),
                      icon: Icons.history_edu_outlined,
                      label: '${context.tr('Exams')} ($examCount)',
                      selected: _workspaceTab == 2,
                      onTap: () => setState(() => _workspaceTab = 2),
                    ),
                    SubjectSummaryPill(
                      key: const ValueKey('subject-summary-pill-3'),
                      icon: Icons.ondemand_video_outlined,
                      label: '${videos.length} ${context.tr('Videos')}',
                      selected: _workspaceTab == 3,
                      onTap: () => setState(() => _workspaceTab = 3),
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
                    '${context.tr('Quizzes')} (${availableQuizzes.length})'),
              ),
              ButtonSegment(
                value: 2,
                label: Text('${context.tr('Exams')} ($visibleExamCount)'),
              ),
              ButtonSegment(
                value: 3,
                label: Text('${context.tr('Videos')} (${videos.length})'),
              ),
            ],
            selected: {_workspaceTab},
            onSelectionChanged: (selection) =>
                setState(() => _workspaceTab = selection.first),
          ),
        ),
        if (_workspaceTab == 1)
          Text(
            context.tr('Available quizzes'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        if (!gradeVerified) ...[
          const SizedBox(height: 12),
          _EmptyCard(
            message: context.tr(
                'Your official grade must be assigned by the System Admin before learning content is available.'),
          ),
        ],
        if (latestResult != null &&
            latestResult.percentage <
                (latestResult.quizId == null
                    ? repository.atRiskThreshold
                    : 50)) ...[
          const SizedBox(height: 12),
          _EmptyCard(
            message: context.tr(
                'At-Risk: your latest score is below the school threshold. Check your Study Plan for revision guidance.'),
          ),
        ],
        const SizedBox(height: 12),
        SwitchListTile(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          tileColor: Colors.white,
          title: Text(context.tr('Offline Mode')),
          subtitle:
              Text(context.tr('Saved books are available without internet.')),
          value: _offlineMode,
          onChanged: (value) => setState(() => _offlineMode = value),
        ),
        if (_offlineMode)
          Card(
            child: ListTile(
              leading: Icon(Icons.cloud_off_outlined),
              title: Text(context.tr('Offline Mode is active')),
              subtitle: Text(
                  context.tr('Unsaved books need an internet connection.')),
            ),
          ),
        const SizedBox(height: 14),
        if (_workspaceTab == 0) ...[
          Text(context.tr('Digital library'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          TextField(
            key: const ValueKey('demo-student-books-search'),
            decoration: InputDecoration(
              prefixIcon: Icon(Icons.search),
              labelText: context.tr('Search books and notes'),
              border: OutlineInputBorder(),
            ),
            onChanged: (value) => setState(() => _booksSearch = value.trim()),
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
                  label: Text(filter),
                  selected: _booksFilter == filter,
                  onSelected: (_) => setState(() => _booksFilter = filter),
                ),
            ],
          ),
          Builder(builder: (context) {
            final query = _booksSearch.toLowerCase();
            final visibleBooks = books.where((material) {
              final type = _demoBookType(material);
              final typeMatches = switch (_booksFilter) {
                'Textbooks' => type == 'textbook',
                'Recommended' => type == 'recommendation',
                'Notes (PDF/Word)' => type == 'pdf_note' || type == 'word_note',
                _ => true,
              };
              return typeMatches &&
                  (query.isEmpty ||
                      material.title.toLowerCase().contains(query) ||
                      material.chapter.toLowerCase().contains(query) ||
                      (material.authorOrSource?.toLowerCase().contains(query) ??
                          false));
            }).toList(growable: false);
            if (visibleBooks.isEmpty) {
              return _EmptyCard(
                message: context
                    .tr('No books match your search and category filters.'),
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
                    for (final material in visibleBooks)
                      SizedBox(
                        width: width,
                        child: _DemoStudentBookCard(
                          material: material,
                          repository: repository,
                          username: widget.user.username,
                          offlineMode: _offlineMode,
                        ),
                      ),
                  ],
                );
              },
            );
          }),
        ] else if (_workspaceTab == 1) ...[
          if (availableQuizzes.isEmpty)
            const _EmptyCard(
              message:
                  'No published quizzes are available for this subject and grade.',
            )
          else
            for (final quiz in availableQuizzes)
              _assessmentLaunchCard(
                title: context.localizedContent(quiz.title, quiz.titleAm),
                subtitle:
                    '${context.localizedContent(quiz.chapter, quiz.chapterAm)} • ${context.tr(quiz.difficulty)} • ${quiz.durationMinutes} ${context.tr('min')} • '
                    '${repository.questions.where((question) => question.quizId == quiz.id).length} ${context.tr('questions')}',
                icon: Icons.timer_outlined,
                onStart: () => _startQuiz(
                  context,
                  repository,
                  repository.questions
                      .where((question) => question.quizId == quiz.id)
                      .toList(),
                  quiz: quiz,
                ),
              ),
        ] else if (_workspaceTab == 2) ...[
          Text(context.tr('Exams'),
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          if (gradeVerified &&
              assignedGrade == 'Grade 8' &&
              widget.user.school == 'MAU Community School') ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('mock-exam-portal-open'),
                  onPressed: () => _openDemoExamPortal(
                    context,
                    repository,
                    widget.user,
                    initialTab: 0,
                  ),
                  icon: const Icon(Icons.schedule),
                  label: Text(context.tr('Mock Exam')),
                ),
                OutlinedButton.icon(
                  key: const ValueKey('regional-exam-portal-open'),
                  onPressed: () => _openDemoExamPortal(
                    context,
                    repository,
                    widget.user,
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
            key: const ValueKey('demo-student-exam-year-dropdown'),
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
          if (visiblePastExams.isEmpty && visiblePastExamPapers.isEmpty)
            _EmptyCard(
              message:
                  context.tr('No published Exams are available for this year.'),
            )
          else ...[
            for (final exam in visiblePastExams)
              Builder(builder: (context) {
                final questionCount = repository.questions
                    .where((question) => question.quizId == exam.id)
                    .length;
                final attempts = subjectResults
                    .where((result) => result.quizId == exam.id)
                    .length;
                return _assessmentLaunchCard(
                  title: context.localizedContent(exam.title, exam.titleAm),
                  subtitle:
                      '${exam.examYear == null ? context.localizedContent(exam.chapter, exam.chapterAm) : context.localizedExamYear(exam.examYear!)} • ${context.tr('Grade 8 Ministry Practice')} • '
                      '${exam.durationMinutes} ${context.tr('min')} • $questionCount ${context.tr('questions')} • '
                      '${attempts == 0 ? context.tr('Not attempted') : '${context.tr('Attempted')} $attempts ${context.tr(attempts == 1 ? 'time' : 'times')}'}',
                  icon: Icons.history_edu_outlined,
                  color: Colors.white,
                  actionLabel:
                      context.tr(attempts == 0 ? 'Start Exam' : 'Retake Exam'),
                  onStart: () => _startQuiz(
                    context,
                    repository,
                    repository.questions
                        .where((question) => question.quizId == exam.id)
                        .toList(),
                    quiz: exam,
                  ),
                );
              }),
            for (final paper in visiblePastExamPapers)
              _MaterialCard(material: paper),
          ],
        ] else ...[
          Text(context.tr('Video lessons'),
              style: Theme.of(context).textTheme.titleLarge),
          if (videos.isEmpty)
            _EmptyCard(
              message: context.tr(
                  'No video lessons are available for this subject and grade.'),
            )
          else
            for (final video in videos)
              _DemoVideoCard(material: video, offlineMode: _offlineMode),
        ],
        if (_workspaceTab != 3) ...[
          const SizedBox(height: 14),
          Text(context.tr('Recent assessment results'),
              style: Theme.of(context).textTheme.titleLarge),
          if (subjectResults.isEmpty)
            _EmptyCard(
              message:
                  context.tr('Complete a practice quiz to see your results.'),
            )
          else
            for (final result in subjectResults.take(5))
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  leading: const CircleAvatar(
                    child: Icon(Icons.fact_check_outlined),
                  ),
                  title: Text(
                    _localizedDemoResultTitle(
                      context,
                      repository,
                      result,
                      fallback: subject,
                    ),
                  ),
                  subtitle: Text(
                    '${result.score}/${result.total} ${context.tr('correct')} • ${_shortDate(result.completedAt)}',
                  ),
                  trailing: Chip(
                    label: Text(
                      result.percentage >= 80
                          ? '${context.tr('Excellent')} ${result.percentage}%'
                          : result.percentage >= 50
                              ? '${context.tr('Good')} ${result.percentage}%'
                              : '${context.tr('At-Risk')} ${result.percentage}%',
                    ),
                  ),
                ),
              ),
        ],
      ],
    );
  }

  IconData _demoSubjectIcon(String subject) => switch (subject) {
        'Mathematics' => Icons.functions,
        'English' => Icons.translate,
        'General Science' => Icons.science_outlined,
        'ሕብረተሰብ' => Icons.public,
        'Citizenship' => Icons.gavel_outlined,
        'አማርኛ' => Icons.menu_book_outlined,
        _ => Icons.school_outlined,
      };

  Widget _buildAnalytics(
    DemoProvider repository,
    List<String> subjects,
    List<DemoQuizResult> results,
    String username,
  ) {
    final student = repository.accounts
        .where((account) => account.user.username == username)
        .firstOrNull;
    if (student == null ||
        !student.gradeVerified ||
        _demoGrade(student.gradeSection) != 'Grade 8' ||
        student.user.school != 'MAU Community School') {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            context.tr(
              'Student analytics are available only for Grade 8 at MAU Community School.',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final allResults = results
        .where((result) =>
            subjects.contains(canonicalSaamepSubject(result.subject)) &&
            (result.quizId == null ||
                repository.quizzes
                        .followedBy(repository.pastExams)
                        .where((quiz) => quiz.id == result.quizId)
                        .firstOrNull
                        ?.grade ==
                    'Grade 8'))
        .toList()
      ..sort((left, right) => right.completedAt.compareTo(left.completedAt));
    bool isPastExam(DemoQuizResult result) =>
        result.assessmentType.toLowerCase().contains('past') ||
        repository.pastExams.any((quiz) => quiz.id == result.quizId);
    final visibleResults = allResults.where((result) {
      if (_analyticsFilter == 'Chapter Quizzes') return !isPastExam(result);
      if (_analyticsFilter == 'Exams') return isPastExam(result);
      return true;
    }).toList(growable: false);
    double subjectScore(String subject) {
      final scores = visibleResults
          .where((result) => canonicalSaamepSubject(result.subject) == subject)
          .map((result) => result.percentage)
          .toList(growable: false);
      if (scores.isEmpty) return 0.0;
      return scores.reduce((left, right) => left + right) / scores.length;
    }

    final pastExams = allResults.where(isPastExam).toList();
    final readiness = pastExams.isEmpty
        ? 0.0
        : (pastExams
                .map((result) => result.percentage)
                .reduce((left, right) => left + right) /
            pastExams.length);
    final excellent =
        visibleResults.where((result) => result.percentage >= 80).length;
    final good = visibleResults
        .where((result) => result.percentage >= 50 && result.percentage < 80)
        .length;
    final atRisk =
        visibleResults.where((result) => result.percentage < 50).length;
    final chapterTotals = <String, (int, int)>{};
    for (final result in visibleResults) {
      final quizQuestions = repository.questions
          .where((question) => question.quizId == result.quizId)
          .toList(growable: false);
      if (quizQuestions.isNotEmpty &&
          result.answers.length == quizQuestions.length) {
        for (var index = 0; index < quizQuestions.length; index++) {
          final question = quizQuestions[index];
          final key =
              '${canonicalSaamepSubject(question.subject)}\u0000${question.chapter}';
          final current = chapterTotals[key] ?? (0, 0);
          chapterTotals[key] = (
            current.$1 +
                (result.answers[index] == question.correctIndex ? 1 : 0),
            current.$2 + 1,
          );
        }
      } else {
        final quiz = repository.quizzes
            .followedBy(repository.pastExams)
            .where((item) => item.id == result.quizId)
            .firstOrNull;
        if (quiz != null) {
          final key =
              '${canonicalSaamepSubject(result.subject)}\u0000${quiz.chapter}';
          final current = chapterTotals[key] ?? (0, 0);
          chapterTotals[key] = (
            current.$1 + result.score,
            current.$2 + result.total,
          );
        }
      }
    }
    final chapterScores = chapterTotals.entries.map((entry) {
      final separator = entry.key.indexOf('\u0000');
      return _DemoAnalyticsScore(
        subject: entry.key.substring(0, separator),
        label: entry.key.substring(separator + 1),
        score:
            entry.value.$2 == 0 ? 0.0 : 100 * entry.value.$1 / entry.value.$2,
        attempts: entry.value.$2,
      );
    }).toList()
      ..sort((left, right) => left.score.compareTo(right.score));
    final subjectScores = [
      for (final subject in subjects)
        _DemoAnalyticsScore(
          subject: subject,
          label: subject,
          score: subjectScore(subject),
          attempts: visibleResults
              .where(
                  (result) => canonicalSaamepSubject(result.subject) == subject)
              .length,
        ),
    ];
    final trend = visibleResults.take(8).toList().reversed.toList();

    return Center(
      child: ConstrainedBox(
        key: const ValueKey('demo-student-analytics-content'),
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
            _demoAnalyticsGrid(
              [
                _DemoReadinessCard(
                    score: readiness, attempts: pastExams.length),
                _DemoMetricCard(
                  label: context.tr('Overall Average Score'),
                  value: '${_demoMean(visibleResults).toStringAsFixed(1)}%',
                  icon: Icons.insights_outlined,
                ),
                _DemoMetricCard(
                  label: context.tr('Assessments Completed'),
                  value: '${visibleResults.length}',
                  icon: Icons.fact_check_outlined,
                ),
                _DemoMetricCard(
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
            _demoAnalyticsGrid([
              _DemoAnalyticsChartCard(
                title: context.tr('Subject Performance'),
                child: Column(
                  children: [
                    for (final score in subjectScores)
                      _DemoAnalyticsBar(score: score),
                  ],
                ),
              ),
              _DemoAnalyticsChartCard(
                title: context.tr('Mastery Breakdown & Score Trend'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _DemoMasteryDistribution(
                      excellent: excellent,
                      good: good,
                      atRisk: atRisk,
                    ),
                    const SizedBox(height: 12),
                    Text(context.tr('Recent score trajectory')),
                    SizedBox(
                      height: 72,
                      width: double.infinity,
                      child: CustomPaint(
                        key: const ValueKey('demo-analytics-score-trend'),
                        painter: _DemoScoreTrendPainter(
                          trend
                              .map((result) => result.percentage.toDouble())
                              .toList(),
                          Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ]),
            const SizedBox(height: 18),
            _DemoAnalyticsHeading(
              title: context.tr('Color-Coded Subject & Chapter Mastery Map'),
              subtitle: context.tr(
                'Expand a subject to identify chapters that need review.',
              ),
            ),
            for (final subject in subjects)
              _DemoSubjectMasteryTile(
                subject: subject,
                score: subjectScore(subject),
                attempts: visibleResults
                    .where((result) =>
                        canonicalSaamepSubject(result.subject) == subject)
                    .length,
                chapters: chapterScores
                    .where((chapter) => chapter.subject == subject)
                    .toList(),
              ),
            const SizedBox(height: 12),
            _DemoAnalyticsHeading(
              title: context.tr('Actionable Recent Results'),
              subtitle: context.tr(
                'Review answers or open your generated remediation plan.',
              ),
            ),
            if (visibleResults.isEmpty)
              _EmptyCard(
                message: context.tr(
                  'Complete an assessment to see your progress here.',
                ),
              )
            else
              for (final result in visibleResults.take(10))
                _DemoAnalyticsResultCard(
                  result: result,
                  isPastExam: isPastExam(result),
                  onReview: () => _reviewDemoResult(repository, result),
                  onStudyPlan: result.percentage < 50
                      ? () => setState(() {
                            _studyPlanFocusSubject =
                                canonicalSaamepSubject(result.subject);
                            _selectedTab = 2;
                          })
                      : null,
                ),
          ],
        ),
      ),
    );
  }

  Widget _demoAnalyticsGrid(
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

  Future<void> _reviewDemoResult(
    DemoProvider repository,
    DemoQuizResult result,
  ) async {
    final questions = repository.questions
        .where((question) => question.quizId == result.quizId)
        .toList(growable: false);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          '${context.tr('Result Review')}: '
          '${_localizedDemoResultTitle(context, repository, result)}',
        ),
        content: SizedBox(
          width: 620,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${context.tr('Score')}: ${result.score}/${result.total} • ${result.percentage}%',
                ),
                const SizedBox(height: 10),
                if (questions.isEmpty)
                  Text(
                    context.tr(
                      'Detailed answer review is unavailable for this saved attempt.',
                    ),
                  )
                else
                  for (var index = 0; index < questions.length; index++)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.localizedContent(
                                questions[index].prompt,
                                questions[index].promptAm,
                              ),
                            ),
                            Text(
                              '${context.tr('Your answer')}: '
                              '${index < result.answers.length && result.answers[index] >= 0 && result.answers[index] < questions[index].options.length ? context.localizedContent(questions[index].options[result.answers[index]], questions[index].optionsAm != null && result.answers[index] < questions[index].optionsAm!.length ? questions[index].optionsAm![result.answers[index]] : null) : context.tr('Not answered')}',
                            ),
                            Text(
                              '${context.tr('Correct answer')}: '
                              '${context.localizedContent(questions[index].options[questions[index].correctIndex], questions[index].optionsAm != null && questions[index].correctIndex < questions[index].optionsAm!.length ? questions[index].optionsAm![questions[index].correctIndex] : null)}',
                            ),
                            TextButton.icon(
                              onPressed: () {
                                final answerIndex =
                                    index < result.answers.length
                                        ? result.answers[index]
                                        : null;
                                final choice = answerIndex != null &&
                                        answerIndex >= 0 &&
                                        answerIndex < 'ABCD'.length
                                    ? 'ABCD'[answerIndex]
                                    : '';
                                final cached = repository.explanationFor(
                                  widget.user.username,
                                  questions[index].id,
                                  choice,
                                );
                                if (_offlineMode && cached == null) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        context.tr('Check Internet Connection'),
                                      ),
                                    ),
                                  );
                                  return;
                                }
                                final explanation = cached ??
                                    _demoStepByStepExplanation(
                                      context,
                                      questions[index],
                                      answerIndex,
                                    );
                                if (cached == null) {
                                  repository.cacheExplanationFor(
                                    widget.user.username,
                                    questions[index].id,
                                    choice,
                                    explanation,
                                  );
                                }
                                showDialog<void>(
                                  context: dialogContext,
                                  builder: (explainContext) => AlertDialog(
                                    title: Text(context.tr('Explain This')),
                                    content: SingleChildScrollView(
                                      child: Column(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            context.localizedContent(
                                              questions[index].prompt,
                                              questions[index].promptAm,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            context.localizedContent(
                                              explanation,
                                              explanation ==
                                                      questions[index]
                                                          .explanation
                                                  ? questions[index]
                                                      .explanationAm
                                                  : null,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(explainContext),
                                        child: Text(context.tr('Close')),
                                      ),
                                    ],
                                  ),
                                );
                              },
                              icon: const Icon(Icons.lightbulb_outline),
                              label: Text(context.tr('Explain This')),
                            ),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(context.tr('Close')),
          ),
        ],
      ),
    );
  }

  Widget _buildStudyPlans(
    DemoProvider repository,
    List<DemoStudyPlan> studyPlans,
    DemoQuizResult? latestResult,
  ) {
    final account = repository.accounts
        .where((item) => item.user.username == widget.user.username)
        .firstOrNull;
    if (account == null ||
        account.user.school != 'MAU Community School' ||
        _demoGrade(account.gradeSection) != 'Grade 8') {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            context.tr(
              'Adaptive Study Plans are available only for Grade 8 at MAU Community School.',
            ),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    final eligiblePlans =
        studyPlans.where((plan) => plan.grade == 'Grade 8').toList();
    final activePlans = eligiblePlans
        .where((plan) => plan.completedDayCount < plan.durationDays);
    final completedPlans = eligiblePlans
        .where((plan) => plan.completedDayCount >= plan.durationDays);
    final visiblePlans =
        (_showCompletedStudyPlans ? completedPlans : activePlans).toList()
          ..sort((left, right) {
            final leftFocused = left.subject == _studyPlanFocusSubject;
            final rightFocused = right.subject == _studyPlanFocusSubject;
            if (leftFocused != rightFocused) return leftFocused ? -1 : 1;
            return right.createdAt.compareTo(left.createdAt);
          });
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(context.tr('Adaptive Study Plan'),
                style: Theme.of(context).textTheme.headlineSmall),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: Icon(Icons.school_outlined, size: 18),
                label: Text(context.tr('Grade 8 • MAU Community School')),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(
                      '${context.tr('Active Plans')} (${activePlans.length})'),
                  selected: !_showCompletedStudyPlans,
                  onSelected: (_) =>
                      setState(() => _showCompletedStudyPlans = false),
                ),
                ChoiceChip(
                  label: Text(
                      '${context.tr('Completed')} (${completedPlans.length})'),
                  selected: _showCompletedStudyPlans,
                  onSelected: (_) =>
                      setState(() => _showCompletedStudyPlans = true),
                ),
              ],
            ),
            if (_studyPlanFocusSubject != null)
              _EmptyCard(
                message: context.tr(
                  'Showing the generated remediation plan for $_studyPlanFocusSubject first.',
                ),
              ),
            const SizedBox(height: 8),
            if (latestResult != null && latestResult.percentage < 50)
              _EmptyCard(
                message: context.tr(
                    'You are below the at-risk threshold. Follow your assigned revision plan to improve your score.'),
              ),
            if (visiblePlans.isEmpty)
              _EmptyCard(
                message: context.tr(
                    'Study plans for this view will appear here when available.'),
              )
            else
              for (final plan in visiblePlans)
                _StudyPlanCard(
                  plan: plan,
                  offlineMode: _offlineMode,
                  onOpenBook: (material) => _openDemoStudentBookReader(
                    context: context,
                    repository: repository,
                    username: widget.user.username,
                    material: material,
                    offlineMode: _offlineMode,
                  ),
                  onReviewResult: (result) =>
                      _reviewDemoResult(repository, result),
                  onRetakeQuiz: (quiz) => _startQuiz(
                    context,
                    repository,
                    repository.questions
                        .where((question) => question.quizId == quiz.id)
                        .toList(growable: false),
                    quiz: quiz,
                  ),
                ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettings() {
    final appearance = context.watch<AppearanceProvider>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          context.tr('Settings'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          context.tr('Personalize your SAAMEP learning experience.'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: Text(context.tr('Dark Mode (Night Mode)')),
                value: appearance.darkMode,
                onChanged: (value) =>
                    unawaited(_updateStudentAppearance(darkMode: value)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.contrast_outlined),
                title: Text(context.tr('High Contrast')),
                value: appearance.highContrast,
                onChanged: (value) =>
                    unawaited(_updateStudentAppearance(highContrast: value)),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _updateStudentAppearance({
    bool? darkMode,
    bool? highContrast,
  }) async {
    final appearance = context.read<AppearanceProvider>();
    try {
      if (darkMode != null) await appearance.setDarkMode(darkMode);
      if (highContrast != null) {
        await appearance.setHighContrast(highContrast);
      }
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${context.tr('Appearance preferences could not be saved.')}: $error',
          ),
        ),
      );
    }
  }

  Widget _buildProfile(DemoAccount account, String assignedGrade) {
    final appearance = context.watch<AppearanceProvider>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(context.tr('Student Profile'),
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 12),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(context.tr('Name')),
                subtitle: Text(account.user.fullName),
                trailing: IconButton(
                  tooltip: context.tr('Edit name'),
                  onPressed: _editDemoStudentName,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.alternate_email),
                title: Text(context.tr('Username')),
                subtitle: Text(account.user.username),
              ),
              ListTile(
                leading: const Icon(Icons.school_outlined),
                title: Text(context.tr('School')),
                subtitle: Text(context.tr(account.user.school)),
              ),
              ListTile(
                leading: const Icon(Icons.class_outlined),
                title: Text(context.tr('Grade and section')),
                subtitle:
                    Text(context.tr(account.gradeSection ?? assignedGrade)),
              ),
              ListTile(
                leading: const Icon(Icons.wc_outlined),
                title: Text(context.tr('Gender')),
                subtitle: Text(account.gender ?? context.tr('Not provided')),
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
                  widget.user.securityQuestion ??
                      context.tr('Recovery question set'),
                ),
                trailing: IconButton(
                  tooltip: context.tr('Update security question'),
                  onPressed: _editDemoStudentSecurityQuestion,
                  icon: const Icon(Icons.edit_outlined),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.password_outlined),
                title: Text(context.tr('Change password')),
                subtitle:
                    Text(context.tr('Verify your current password first.')),
                trailing: IconButton(
                  tooltip: context.tr('Change password'),
                  onPressed: _changeDemoStudentPassword,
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
        if (MediaQuery.sizeOf(context).width < 960)
          OutlinedButton.icon(
            onPressed: () => unawaited(_logoutStudent(context)),
            icon: const Icon(Icons.logout),
            label: Text(context.tr('Logout')),
          ),
      ],
    );
  }

  Future<void> _editDemoStudentName() async {
    final controller = TextEditingController(text: widget.user.fullName);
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
    final auth = context.read<AuthProvider>();
    final success = await auth.updateStudentProfile(fullName: name);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? context.tr('Profile updated.')
              : auth.errorMessage ?? 'Profile update failed.'),
        ),
      );
    }
  }

  Future<void> _editDemoStudentSecurityQuestion() async {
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
                decoration: InputDecoration(labelText: context.tr('Answer')),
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? context.tr('Security question updated.')
              : auth.errorMessage ?? 'Security question update failed.'),
        ),
      );
    }
  }

  Future<void> _changeDemoStudentPassword() async {
    final currentController = TextEditingController();
    final newController = TextEditingController();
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
              decoration:
                  InputDecoration(labelText: context.tr('Current password')),
            ),
            TextField(
              controller: newController,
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
    final newPassword = newController.text;
    currentController.dispose();
    newController.dispose();
    if (submitted != true || !mounted) return;
    final auth = context.read<AuthProvider>();
    final success = await auth.changeStudentPassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
    );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success
              ? context.tr('Password updated.')
              : auth.errorMessage ?? 'Password update failed.'),
        ),
      );
    }
  }

  DemoQuizResult? _latestResult(
    List<DemoQuizResult> results,
    String subject,
  ) {
    DemoQuizResult? latest;
    for (final result in results.where(
      (item) => canonicalSaamepSubject(item.subject) == subject,
    )) {
      if (latest == null || result.completedAt.isAfter(latest.completedAt)) {
        latest = result;
      }
    }
    return latest;
  }

  Future<void> _logoutStudent(BuildContext context) async {
    try {
      await context.read<AuthProvider>().logout();
    } on AuthFailure catch (failure) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
      }
    } finally {
      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
          (route) => false,
        );
      }
    }
  }

  Future<void> _startQuiz(
    BuildContext context,
    DemoProvider repository,
    List<DemoQuestion> questions, {
    DemoQuiz? quiz,
    bool fullScreen = false,
  }) async {
    if (questions.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.tr('This quiz has no questions yet.')),
        ),
      );
      return;
    }
    final runner = _TimedQuizDialog(
      repository: repository,
      username: widget.user.username,
      subject: quiz?.isComprehensive == true ? 'All Subjects' : _subject,
      questions: questions,
      quiz: quiz,
      fullScreen: fullScreen,
    );
    final submission = fullScreen
        ? await Navigator.of(context, rootNavigator: true)
            .push<_QuizSubmission>(
            MaterialPageRoute(builder: (_) => runner),
          )
        : await showDialog<_QuizSubmission>(
            context: context,
            barrierDismissible: false,
            builder: (_) => runner,
          );
    if (!context.mounted || submission == null) return;
    final result = submission.result;
    final isAtRisk = result.percentage < 50;
    final resultStatus = isAtRisk
        ? context.tr('At-Risk (< 50%)')
        : result.percentage >= 80
            ? context.tr('Excellent')
            : context.tr('Good');
    final resultStatusColor = isAtRisk
        ? const Color(0xFF991B1B)
        : result.percentage >= 80
            ? const Color(0xFF166534)
            : const Color(0xFFD97706);
    final resultStatusBackground = isAtRisk
        ? const Color(0xFFFEE2E2)
        : result.percentage >= 80
            ? const Color(0xFFDCFCE7)
            : const Color(0xFFFEF3C7);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          '${quiz == null ? context.tr('Practice complete') : context.localizedContent(quiz.title, quiz.titleAm)}: ${result.percentage}%',
        ),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${context.tr('Score')}: ${result.score}/${result.total} '
                '(${result.percentage}%).',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Chip(
                avatar: Icon(
                  isAtRisk
                      ? Icons.warning_amber_rounded
                      : Icons.check_circle_outline,
                  color: resultStatusColor,
                ),
                label: Text(
                  resultStatus,
                  style: TextStyle(
                    color: resultStatusColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                backgroundColor: resultStatusBackground,
              ),
              const SizedBox(height: 12),
              for (var index = 0; index < questions.length; index++)
                Card(
                  child: ListTile(
                    title: Text('${context.tr('Question')} ${index + 1}'),
                    subtitle: Text(
                      '${context.tr('Correct answer')}: '
                      '${context.localizedContent(questions[index].options[questions[index].correctIndex], questions[index].optionsAm != null && questions[index].correctIndex < questions[index].optionsAm!.length ? questions[index].optionsAm![questions[index].correctIndex] : null)}',
                    ),
                    trailing: TextButton(
                      onPressed: () {
                        final question = questions[index];
                        final answerIndex = index < submission.answers.length
                            ? submission.answers[index]
                            : -1;
                        final selectedIndex = answerIndex >= 0 &&
                                answerIndex < question.options.length &&
                                answerIndex < 'ABCD'.length
                            ? answerIndex
                            : null;
                        final choice =
                            selectedIndex == null ? '' : 'ABCD'[selectedIndex];
                        final cached = repository.explanationFor(
                          widget.user.username,
                          question.id,
                          choice,
                        );
                        if (_offlineMode && cached == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.tr('Check Internet Connection'),
                              ),
                            ),
                          );
                          return;
                        }
                        final explanation = cached ??
                            _demoStepByStepExplanation(
                              context,
                              question,
                              selectedIndex,
                            );
                        if (cached == null) {
                          repository.cacheExplanationFor(
                            widget.user.username,
                            question.id,
                            choice,
                            explanation,
                          );
                        }

                        showDialog<void>(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: Text(context.tr('Step-by-step explanation')),
                            content: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 640),
                              child: SingleChildScrollView(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      context.localizedContent(
                                        question.prompt,
                                        question.promptAm,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      '${context.tr('Your answer')}: ${selectedIndex == null ? context.tr('Not answered') : context.localizedContent(question.options[selectedIndex], question.optionsAm != null && selectedIndex < question.optionsAm!.length ? question.optionsAm![selectedIndex] : null)}',
                                    ),
                                    Text(
                                      '${context.tr('Correct answer')}: ${context.localizedContent(question.options[question.correctIndex], question.optionsAm != null && question.correctIndex < question.optionsAm!.length ? question.optionsAm![question.correctIndex] : null)}',
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      context.localizedContent(
                                        explanation,
                                        explanation == question.explanation
                                            ? question.explanationAm
                                            : null,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Chip(
                                      label: Text(
                                        cached != null
                                            ? _offlineMode
                                                ? context.tr('Saved Offline')
                                                : context.tr('Cached')
                                            : context.tr('Demo Solution'),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(context.tr('Close')),
                              ),
                            ],
                          ),
                        );
                      },
                      child: Text(context.tr('Explain This')),
                    ),
                  ),
                ),
              if (result.percentage <
                  (quiz == null ? repository.atRiskThreshold : 50)) ...[
                const Divider(),
                _StudyPlanCard(
                  plan: _lastOrNull(repository.plansFor(widget.user.username)),
                ),
              ],
            ],
          ),
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Continue studying')),
          ),
        ],
      ),
    );
    setState(() {});
  }

  Future<void> _openDemoExamPortal(
    BuildContext context,
    DemoProvider repository,
    AuthUserEntity student, {
    required int initialTab,
  }) async {
    final demos = [...repository.mockExams, ...repository.pastExams]
        .where((quiz) =>
            quiz.isPublished &&
            _demoGrade(quiz.grade) == 'Grade 8' &&
            quiz.examYear != null)
        .toList(growable: false);
    final papers = [
      for (final quiz in demos)
        StudentExamPaper(
          id: quiz.id,
          title: quiz.title,
          titleAm: quiz.titleAm,
          subject: quiz.subject,
          examMode: quiz.examMode,
          examYear: quiz.examYear!,
          durationMinutes: quiz.durationMinutes,
          questionCount: repository.questions
              .where((question) => question.quizId == quiz.id)
              .length,
          isComprehensive: quiz.isComprehensive,
        ),
    ];
    await Navigator.of(context, rootNavigator: true).push<void>(
      MaterialPageRoute(
        builder: (_) => RegionalMockExamPortal(
          student: student,
          schoolStudentId: student.id,
          gradeSection: student.gradeSection ?? 'Grade 8',
          papers: papers,
          demoMode: true,
          initialTab: initialTab,
          onUnlock: (paper, {pin, required ethicsCertified}) async {
            final verified = repository.verifyExamGateway(
              username: student.username,
              examId: paper.id,
              pin: pin,
              ethicsCertified: ethicsCertified,
            );
            if (!verified) {
              throw StateError(
                'The exam PIN or ethics certification is invalid.',
              );
            }
            final quizQuestions = repository.questions
                .where((question) => question.quizId == paper.id)
                .toList(growable: false);
            return StudentExamSession(
              sessionToken: 'demo-${student.username}-${paper.id}',
              paper: paper,
              questions: [
                for (final question in quizQuestions)
                  StudentExamQuestion(
                    id: question.id,
                    prompt: context.localizedContent(
                      question.prompt,
                      question.promptAm,
                    ),
                    options: [
                      for (var index = 0;
                          index < question.options.length;
                          index++)
                        context.localizedContent(
                          question.options[index],
                          question.optionsAm != null &&
                                  index < question.optionsAm!.length
                              ? question.optionsAm![index]
                              : null,
                        ),
                    ],
                  ),
              ],
            );
          },
          onStartExam: (paper, _) async {
            final quiz = demos.firstWhere((item) => item.id == paper.id);
            final quizQuestions = repository.questions
                .where((question) => question.quizId == paper.id)
                .toList(growable: false);
            await _startQuiz(
              context,
              repository,
              quizQuestions,
              quiz: quiz,
              fullScreen: true,
            );
          },
        ),
      ),
    );
  }

  String _shortDate(DateTime date) => '${date.month}/${date.day}/${date.year}';

  String _demoStepByStepExplanation(
    BuildContext context,
    DemoQuestion question,
    int? choice,
  ) {
    final selectedOption = choice != null &&
            choice >= 0 &&
            choice < question.options.length
        ? context.localizedContent(
            question.options[choice],
            question.optionsAm != null && choice < question.optionsAm!.length
                ? question.optionsAm![choice]
                : null,
          )
        : '';
    final correctOption = context.localizedContent(
      question.options[question.correctIndex],
      question.optionsAm != null &&
              question.correctIndex < question.optionsAm!.length
          ? question.optionsAm![question.correctIndex]
          : null,
    );
    final choiceText = choice == null
        ? context.tr('No answer was selected.')
        : '${context.tr('You selected')} "$selectedOption".';
    final hint = context
        .localizedContent(
          question.explanation,
          question.explanationAm,
        )
        .trim();
    return [
      '1. ${context.tr('Read the question and identify the key idea in')} ${context.localizedSubject(question.subject)}, ${context.localizedContent(question.chapter, question.chapterAm)}.',
      '2. $choiceText',
      '3. ${context.tr('The correct answer is')} "$correctOption".',
      if (hint.isNotEmpty) '4. ${context.tr('Solution hint')}: $hint',
      '5. ${context.tr('Check your understanding by explaining why the correct option fits.')}',
    ].join('\n\n');
  }
}

class _QuizSubmission {
  const _QuizSubmission(this.result, this.answers);

  final DemoQuizResult result;
  final List<int> answers;
}

class _TeacherStudyPlanRequest {
  const _TeacherStudyPlanRequest(this.subject, this.durationDays);

  final String subject;
  final int durationDays;
}

class _DemoAnalyticsAttempt {
  const _DemoAnalyticsAttempt({
    required this.student,
    required this.result,
    required this.subject,
    required this.chapter,
    required this.isPastExam,
  });

  final DemoAccount student;
  final DemoQuizResult result;
  final String subject;
  final String chapter;
  final bool isPastExam;
}

class _DemoPlannerQueueItem {
  const _DemoPlannerQueueItem({
    required this.student,
    required this.subject,
    required this.grade,
    required this.chapter,
    required this.weakTopic,
    required this.assessment,
    required this.score,
    required this.completedAt,
    required this.existingPlan,
  });

  final DemoAccount student;
  final String subject;
  final int grade;
  final String chapter;
  final String weakTopic;
  final String assessment;
  final int score;
  final DateTime completedAt;
  final DemoStudyPlan? existingPlan;
}

class _DemoStudyPlanDraft {
  const _DemoStudyPlanDraft({
    required this.durationDays,
    required this.weakTopic,
    required this.guidance,
    required this.dailyFocus,
    required this.bookIds,
    required this.videoIds,
    required this.quizIds,
  });

  final int durationDays;
  final String weakTopic;
  final String guidance;
  final List<String> dailyFocus;
  final List<String> bookIds;
  final List<String> videoIds;
  final List<String> quizIds;
}

class _TimedQuizDialog extends StatelessWidget {
  const _TimedQuizDialog({
    required this.repository,
    required this.username,
    required this.subject,
    required this.questions,
    this.quiz,
    this.fullScreen = false,
  });

  final DemoProvider repository;
  final String username;
  final String subject;
  final List<DemoQuestion> questions;
  final DemoQuiz? quiz;
  final bool fullScreen;

  @override
  Widget build(BuildContext context) => ExamTakingScreen<_QuizSubmission>(
        title: quiz == null
            ? '${context.localizedSubject(subject)} ${context.tr('practice')}'
            : context.localizedContent(quiz!.title, quiz!.titleAm),
        durationMinutes: quiz?.durationMinutes ?? 3,
        fullScreen: fullScreen,
        questions: [
          for (final question in questions)
            ExamQuestionDisplay(
              prompt: context.localizedContent(
                question.prompt,
                question.promptAm,
              ),
              options: [
                for (var index = 0; index < question.options.length; index++)
                  context.localizedContent(
                    question.options[index],
                    question.optionsAm != null &&
                            index < question.optionsAm!.length
                        ? question.optionsAm![index]
                        : null,
                  ),
              ],
            ),
        ],
        onSubmit: (answers) async {
          final result = repository.submitQuiz(
            username: username,
            subject: subject,
            answers: answers,
            assessmentType: quiz?.examType == 'PAST_EXAM'
                ? 'Past Exam'
                : quiz?.examMode == 'mock_exam'
                    ? 'Mock Exam'
                    : 'Quiz',
            quizId: quiz?.id,
          );
          return _QuizSubmission(result, List.unmodifiable(answers));
        },
      );
}

const _teacherSections = [
  'Content',
  'Students',
  'Analytics',
  'Planner',
  'Profile',
];

const _teacherSectionIcons = [
  Icons.assignment_outlined,
  Icons.group_outlined,
  Icons.bar_chart_outlined,
  Icons.calendar_today_outlined,
  Icons.person_outline,
];

const _parentTabs = [
  'Children',
  'Progress',
  'Study Plan',
  'Profile',
];

const _parentTabIcons = [
  Icons.people_alt_outlined,
  Icons.analytics_outlined,
  Icons.calendar_month_outlined,
  Icons.person_outline,
];

String _localizedChapter(BuildContext context, String chapter) {
  if (!AppLocalizations.of(context).isAmharic) return chapter;
  final match = RegExp(r'(Chapter|Unit)\s*(\d+)', caseSensitive: false)
      .firstMatch(chapter);
  if (match == null) return context.tr('Chapter');
  final label = match.group(1)!.toLowerCase() == 'unit'
      ? context.tr('Unit')
      : context.tr('Chapter');
  return '$label ${match.group(2)}';
}

const _teacherGrades = AppConstants.gradeLevels;

ThemeData _teacherTheme(
  ThemeData base, {
  required bool dark,
  required bool highContrast,
}) {
  final canvas = dark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FB);
  final surface = dark ? const Color(0xFF1E293B) : Colors.white;
  final raised = dark ? const Color(0xFF1E293B) : Colors.white;
  final inputFill = dark ? const Color(0xFF1E293B) : Colors.white;
  const blue = Color(0xFF059669);
  const buttonBlue = Color(0xFF059669);
  const green = Color(0xFF65A30D);
  final ink = dark ? const Color(0xFFF9FAFB) : const Color(0xFF111827);
  final muted = dark ? const Color(0xFFCBD5E1) : const Color(0xFF4B5563);
  final border = highContrast
      ? (dark ? Colors.white : Colors.black)
      : dark
          ? const Color(0xFF475569)
          : const Color(0xFFCBD5E1);
  final scheme = base.colorScheme.copyWith(
    brightness: dark ? Brightness.dark : Brightness.light,
    primary: blue,
    onPrimary: Colors.white,
    secondary: green,
    onSecondary: Colors.white,
    surface: surface,
    surfaceContainerLowest: canvas,
    surfaceContainerLow: surface,
    surfaceContainer: raised,
    surfaceContainerHigh:
        dark ? const Color(0xFF334155) : const Color(0xFFF1F5F9),
    primaryContainer: dark ? const Color(0xFF243B64) : const Color(0xFFEAF1FF),
    onPrimaryContainer: ink,
    outline: border,
    onSurface: ink,
    onSurfaceVariant: muted,
  );
  return base.copyWith(
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    textTheme: base.textTheme.apply(bodyColor: ink, displayColor: ink).copyWith(
          titleLarge: TextStyle(
            color: ink,
            fontSize: 22,
            fontWeight: FontWeight.w700,
          ),
          titleMedium: TextStyle(
            color: ink,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
          bodyMedium: TextStyle(color: muted),
          bodySmall: TextStyle(color: muted),
          bodyLarge: TextStyle(color: ink),
        ),
    scaffoldBackgroundColor: canvas,
    canvasColor: surface,
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: blue,
      foregroundColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      titleTextStyle: const TextStyle(
        color: Colors.white,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: base.cardTheme.copyWith(
      color: surface,
      elevation: 0,
      shadowColor: const Color(0x180F172A),
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
        ),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: inputFill,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: blue, width: 1.5),
      ),
      labelStyle: TextStyle(
        color: dark ? muted : const Color(0xFF374151),
      ),
      floatingLabelStyle: TextStyle(
        color: dark ? blue : const Color(0xFF374151),
      ),
      hintStyle: TextStyle(
        color: dark ? const Color(0xFF9CA3AF) : const Color(0xFF6B7280),
      ),
    ),
    popupMenuTheme: base.popupMenuTheme.copyWith(
      color: surface,
      textStyle: TextStyle(color: ink),
    ),
    dialogTheme: base.dialogTheme.copyWith(
      backgroundColor: surface,
      titleTextStyle: TextStyle(
        color: ink,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
      contentTextStyle: TextStyle(color: muted),
    ),
    dropdownMenuTheme: base.dropdownMenuTheme.copyWith(
      textStyle: TextStyle(color: ink),
      menuStyle: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(surface),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: buttonBlue,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        textStyle: const TextStyle(fontWeight: FontWeight.w700),
      ),
    ),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      backgroundColor: dark ? surface : Colors.white,
      indicatorColor: Colors.transparent,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>((states) {
        final active = states.contains(WidgetState.selected);
        return TextStyle(
          color: active ? blue : const Color(0xFF4B5563),
          fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith<IconThemeData>((states) {
        final active = states.contains(WidgetState.selected);
        return IconThemeData(
          color: active ? blue : const Color(0xFF4B5563),
        );
      }),
    ),
    drawerTheme: base.drawerTheme.copyWith(backgroundColor: surface),
  );
}

bool _isValidYouTubeUrl(String value) {
  return extractYouTubeVideoId(value) != null;
}

String _teacherGradeOption(String value) {
  return AppConstants.normalizeGrade(value);
}

class _TeacherDashboard extends StatefulWidget {
  const _TeacherDashboard();

  @override
  State<_TeacherDashboard> createState() => _TeacherDashboardState();
}

class _TeacherDashboardState extends State<_TeacherDashboard>
    with SingleTickerProviderStateMixin {
  late final TabController _contentTabController;
  final _title = TextEditingController();
  final _titleAm = TextEditingController();
  final _quizTitle = TextEditingController();
  final _quizTitleAm = TextEditingController();
  final _quizChapter = TextEditingController();
  final _quizChapterAm = TextEditingController();
  final _grade = TextEditingController(text: AppConstants.defaultGrade);
  final _chapter = TextEditingController();
  final _chapterAm = TextEditingController();
  final _content = TextEditingController();
  final _contentAm = TextEditingController();
  final _videoDescription = TextEditingController();
  final _videoDescriptionAm = TextEditingController();
  final _videoDuration = TextEditingController();
  final _prompt = TextEditingController();
  final _promptAm = TextEditingController();
  final _explanation = TextEditingController();
  final _explanationAm = TextEditingController();
  final _planChapters = TextEditingController();
  final _studentSearchController = TextEditingController();
  final _options = List.generate(4, (_) => TextEditingController());
  final _optionsAm = List.generate(4, (_) => TextEditingController());
  final _quizPrompt = TextEditingController();
  final _quizPromptAm = TextEditingController();
  final _quizExplanation = TextEditingController();
  final _quizExplanationAm = TextEditingController();
  final _quizOptions = List.generate(4, (_) => TextEditingController());
  final _quizOptionsAm = List.generate(4, (_) => TextEditingController());
  String _materialSubject = 'Mathematics';
  String _materialKind = 'Textbook';
  String _questionSubject = 'Mathematics';
  String _planSubject = 'Mathematics';
  String _selectedSubject = 'Mathematics';
  String _studentSearch = '';
  String? _editingMaterialId;
  String? _editingQuestionId;
  String? _editingQuizId;
  String _editingQuizType = 'CHAPTER_QUIZ';
  String? _editingQuizQuestionId;
  String? _selectedQuizId;
  int _selectedSection = 0;
  int _correctAnswer = 0;
  int _quizCorrectAnswer = 0;
  int _quizGrade = 8;
  int _quizDuration = 10;
  String _quizExamYear = '2015 E.C.';
  bool _quizPublished = false;
  String _studentGradeFilter = 'All';
  String _studentSection = 'All';
  String _studentRiskFilter = 'All';
  String _analyticsSubjectFilter = 'All Subjects';
  String _analyticsGradeFilter = 'All';
  String _analyticsAssessmentFilter = 'All';
  String _plannerSubjectFilter = 'All Subjects';
  String _plannerGradeFilter = 'All';

  @override
  void initState() {
    super.initState();
    _contentTabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _contentTabController.dispose();
    _title.dispose();
    _titleAm.dispose();
    _quizTitle.dispose();
    _quizTitleAm.dispose();
    _quizChapter.dispose();
    _quizChapterAm.dispose();
    _grade.dispose();
    _chapter.dispose();
    _chapterAm.dispose();
    _content.dispose();
    _contentAm.dispose();
    _videoDescription.dispose();
    _videoDescriptionAm.dispose();
    _videoDuration.dispose();
    _prompt.dispose();
    _promptAm.dispose();
    _explanation.dispose();
    _explanationAm.dispose();
    _quizPrompt.dispose();
    _quizPromptAm.dispose();
    _quizExplanation.dispose();
    _quizExplanationAm.dispose();
    _planChapters.dispose();
    _studentSearchController.dispose();
    for (final option in _options) {
      option.dispose();
    }
    for (final option in _optionsAm) {
      option.dispose();
    }
    for (final option in _quizOptions) {
      option.dispose();
    }
    for (final option in _quizOptionsAm) {
      option.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<DemoProvider?>();
    if (repository == null) return const SizedBox.shrink();
    final authUser = context.watch<AuthProvider>().user;
    final appearance = context.watch<AppearanceProvider>();
    final allStudents = repository.accounts
        .where((account) =>
            account.user.role == UserRole.student &&
            account.user.status == AccountStatus.active &&
            account.user.school == AppConstants.schoolName &&
            _teacherStudentGrade(account.gradeSection) == 'grade 8')
        .toList();
    return Theme(
      data: _teacherTheme(
        Theme.of(context),
        dark: appearance.darkMode,
        highContrast: appearance.highContrast,
      ),
      child: Scaffold(
        appBar: DashboardChromeHeader(
          title: context.tr('Teacher Dashboard'),
          sections: _teacherSections,
          selectedIndex: _selectedSection,
          menuTooltip: context.tr('Open teacher navigation'),
          onSectionSelected: (index) =>
              setState(() => _selectedSection = index),
          onSignOut: () => unawaited(_confirmTeacherLogout(context)),
          showMenuButton: true,
          actions: [
            IconButton(
              tooltip: context.tr('Refresh teacher data'),
              onPressed: () {
                context.read<DemoProvider?>()?.refresh();
                _message(context.tr('Teacher data refreshed.'));
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: DashboardChromeBody(
          child: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1180),
                child: Column(
                  children: [
                    if (_selectedSection == 0)
                      Material(
                        color: Theme.of(context).colorScheme.surface,
                        child: TabBar(
                          controller: _contentTabController,
                          isScrollable: false,
                          indicatorColor: const Color(0xFF059669),
                          indicatorWeight: 3,
                          labelColor: const Color(0xFF047857),
                          unselectedLabelColor:
                              Theme.of(context).colorScheme.onSurfaceVariant,
                          tabs: [
                            Tab(
                                icon: Icon(Icons.menu_book_outlined),
                                text: context.tr('Books')),
                            Tab(
                                icon: Icon(Icons.quiz_outlined),
                                text: context.tr('Quizzes')),
                            Tab(
                                icon: Icon(Icons.history_edu_outlined),
                                text: context.tr('Past Exams')),
                            Tab(
                                icon: Icon(Icons.play_circle_outline),
                                text: context.tr('Videos')),
                          ],
                        ),
                      ),
                    Expanded(
                      child: IndexedStack(
                        index: _selectedSection,
                        children: [
                          _buildContent(repository),
                          _buildStudents(repository, allStudents),
                          _buildAnalytics(repository, allStudents),
                          _buildPlanner(repository, allStudents),
                          _buildProfile(context),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        drawer: Drawer(
          child: SafeArea(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                DrawerHeader(
                  decoration: const BoxDecoration(color: Color(0xFFEAF1FF)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      const Icon(
                        Icons.cast_for_education,
                        size: 36,
                        color: Color(0xFF1A66F5),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        authUser?.fullName ?? context.tr('Teacher'),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF172033),
                        ),
                      ),
                      Text(
                        '@${authUser?.username ?? 'teacher'} • ${context.localizedSubject(_selectedSubject)}',
                        style: const TextStyle(color: Color(0xFF4B5563)),
                      ),
                      Text(
                        context.tr(
                            'Mekdela Amba University (MAU) Community School'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Color(0xFF4B5563),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.dark_mode_outlined),
                  title: Text(context.tr('Dark theme')),
                  value: appearance.darkMode,
                  onChanged: (value) =>
                      unawaited(_setAppearance(darkMode: value)),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.contrast_outlined),
                  title: Text(context.tr('High contrast')),
                  value: appearance.highContrast,
                  onChanged: (value) =>
                      unawaited(_setAppearance(highContrast: value)),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                  child: Text(
                    context.tr('Teaching subjects'),
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                for (final subject in repository.subjects)
                  ListTile(
                    leading: const Icon(Icons.menu_book_outlined),
                    title: Text(context.localizedSubject(subject)),
                    selected: subject == _selectedSubject,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() {
                        _selectedSubject = subject;
                        _materialSubject = subject;
                        _questionSubject = subject;
                        _planSubject = subject;
                      });
                    },
                  ),
                const Divider(),
                for (var index = 0; index < _teacherSections.length; index++)
                  ListTile(
                    leading: Icon(_teacherSectionIcons[index]),
                    title: Text(context.tr(_teacherSections[index])),
                    selected: _selectedSection == index,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _selectedSection = index);
                    },
                  ),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(context.tr('Logout')),
                  onTap: () {
                    Navigator.pop(context);
                    unawaited(_confirmTeacherLogout(context));
                  },
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: DashboardChromeFooter(
          child: NavigationBar(
            selectedIndex: _selectedSection,
            onDestinationSelected: (index) =>
                setState(() => _selectedSection = index),
            destinations: [
              for (var index = 0; index < _teacherSections.length; index++)
                NavigationDestination(
                  icon: Icon(_teacherSectionIcons[index]),
                  label: context.tr(_teacherSections[index]),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(DemoProvider repository) => Column(
        children: [
          Expanded(
            child: TabBarView(
              controller: _contentTabController,
              children: [
                _buildBooksTab(repository),
                _buildQuestionTab(repository, 'Quiz'),
                _buildQuestionTab(repository, 'Past Exam'),
                _buildVideosTab(repository),
              ],
            ),
          ),
        ],
      );

  Widget _buildBooksTab(DemoProvider repository) {
    final books = repository.materials
        .where((material) => _isBookMaterialType(material.kind))
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _sectionTitle(context, context.tr('Upload Books')),
        Text(
          context.tr(
              'Upload one textbook and one recommendation book for your subject'),
          style: TextStyle(color: Color(0xFF4B5563)),
        ),
        const SizedBox(height: 14),
        _bookUploadCard(
          repository: repository,
          kind: 'Textbook',
          description: 'Main textbook for the subject',
          badgeColor: const Color(0xFFE7F1FF),
          iconColor: const Color(0xFF1488EC),
          buttonColor: const Color(0xFF1488EC),
        ),
        _bookUploadCard(
          repository: repository,
          kind: 'Recommendation Book',
          description: 'Additional reference book',
          badgeColor: const Color(0xFFF3E8F7),
          iconColor: const Color(0xFF8E17A8),
          buttonColor: const Color(0xFF8E17A8),
        ),
        const SizedBox(height: 12),
        _sectionTitle(context, context.tr('Uploaded Books')),
        if (books.isEmpty)
          _EmptyCard(
              message: context.tr('No books or materials have been uploaded.'))
        else
          for (final material in books) _uploadedBookCard(repository, material),
      ],
    );
  }

  Widget _bookUploadCard({
    required DemoProvider repository,
    required String kind,
    required String description,
    required Color badgeColor,
    required Color iconColor,
    required Color buttonColor,
  }) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: badgeColor,
                    child: Icon(Icons.menu_book_outlined, color: iconColor),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr(kind),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 3),
                        Text(context.tr(description), softWrap: true),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: buttonColor,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 48),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: () => _selectBookFile(repository, kind),
                  icon: const Icon(Icons.upload_file),
                  label: Text(context.tr('Upload PDF / Word')),
                ),
              ),
            ],
          ),
        ),
      );

  Future<void> _selectBookFile(DemoProvider repository, String kind) async {
    try {
      final file = await pickMaterialFile();
      if (file == null || !mounted) return;
      await _showBookEditor(repository, kind: kind, pickedFile: file);
    } on FormatException catch (error) {
      if (mounted) _message(error.message);
    }
  }

  Future<void> _showBookEditor(
    DemoProvider repository, {
    required String kind,
    DemoMaterial? existing,
    PickedMaterialFile? pickedFile,
  }) async {
    var subject = repository.subjects.contains(existing?.subject)
        ? existing!.subject
        : repository.subjects.first;
    var grade = _teacherGradeOption(existing?.grade ?? 'Grade 8');
    var type = existing == null
        ? kind
        : existing.kind == 'Reference Book' ||
                existing.kind == 'Recommendation Book'
            ? 'Recommendation Book'
            : 'Textbook';
    PickedMaterialFile? selectedFile = pickedFile;
    var fileName = pickedFile?.name ?? existing?.fileName;
    var fileStorageKey = existing?.fileStorageKey;
    final titleAmController = TextEditingController(
      text: existing?.titleAm ?? '',
    );
    final linkController = TextEditingController(
      text: existing?.sourceType == 'link' ? existing!.content : '',
    );
    final formKey = GlobalKey<FormState>();

    try {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(
              existing == null
                  ? '${context.tr('Upload')} ${context.tr(kind)}'
                  : context.tr('Edit book'),
            ),
            content: SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<String>(
                        key: ValueKey('book-editor-subject-$subject'),
                        isExpanded: true,
                        initialValue: subject,
                        decoration:
                            InputDecoration(labelText: context.tr('Subject')),
                        items: repository.subjects
                            .map((item) => DropdownMenuItem(
                                  value: item,
                                  child: Text(context.localizedSubject(item)),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => subject = value);
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<int>(
                        key: ValueKey(
                          'book-editor-grade-${AppConstants.gradeLevel(grade)}',
                        ),
                        isExpanded: true,
                        initialValue: AppConstants.gradeLevel(grade),
                        decoration:
                            InputDecoration(labelText: context.tr('Grade')),
                        items: _teacherGrades
                            .map((item) => DropdownMenuItem<int>(
                                  value: item,
                                  child: Text(AppConstants.gradeLabel(item)),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(
                              () => grade = AppConstants.gradeLabel(value),
                            );
                          }
                        },
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
                        key: ValueKey('book-editor-type-$type'),
                        isExpanded: true,
                        initialValue: type,
                        decoration: InputDecoration(
                            labelText: context.tr('Material type')),
                        items: [
                          DropdownMenuItem(
                            value: 'Textbook',
                            child: Text(context.tr('Textbook')),
                          ),
                          DropdownMenuItem(
                            value: 'Recommendation Book',
                            child: Text(context.tr('Recommendation Book')),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) setDialogState(() => type = value);
                        },
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: titleAmController,
                        decoration: InputDecoration(
                          labelText: context.tr('Title (Amharic)'),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          fileName ?? context.tr('No file selected'),
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            final replacement = await pickMaterialFile();
                            if (replacement != null && dialogContext.mounted) {
                              selectedFile = replacement;
                              linkController.clear();
                              setDialogState(() {
                                fileName = replacement.name;
                              });
                            }
                          } on FormatException catch (error) {
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(content: Text(error.message)),
                              );
                            }
                          }
                        },
                        icon: const Icon(Icons.upload_file),
                        label: Text(
                          fileName == null
                              ? context.tr('Upload PDF / Word')
                              : context.tr('Replace file'),
                        ),
                      ),
                      TextField(
                        controller: linkController,
                        keyboardType: TextInputType.url,
                        decoration: InputDecoration(
                          labelText: context
                              .tr('Paste PDF / Word / Google Drive Link'),
                        ),
                        onChanged: (value) {
                          if (value.trim().isNotEmpty) {
                            setDialogState(() {
                              selectedFile = null;
                              fileName = null;
                            });
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(context.tr('Cancel')),
              ),
              FilledButton(
                onPressed: () async {
                  final link = linkController.text.trim();
                  final uri = Uri.tryParse(link);
                  final hasValidLink = uri != null &&
                      (uri.scheme == 'https' || uri.scheme == 'http') &&
                      uri.host.isNotEmpty;
                  if (link.isNotEmpty && !hasValidLink) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(
                        content: Text(
                          context.tr(
                              'Enter a valid PDF, Word, or Google Drive link.'),
                        ),
                      ),
                    );
                    return;
                  }
                  if (selectedFile == null &&
                      link.isEmpty &&
                      fileStorageKey == null &&
                      existing?.hasFile != true) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(
                        content: Text(
                          context.tr(
                              'Choose a PDF/Word file or paste a book link.'),
                        ),
                      ),
                    );
                    return;
                  }
                  try {
                    var nextStorageKey = fileStorageKey;
                    if (selectedFile != null) {
                      nextStorageKey =
                          'demo-book-${DateTime.now().microsecondsSinceEpoch}';
                      await writeDemoBookFile(
                        nextStorageKey,
                        selectedFile!.bytes,
                      );
                    } else if (link.isNotEmpty) {
                      nextStorageKey = null;
                    } else if (existing?.fileDataBase64 != null) {
                      nextStorageKey =
                          'demo-book-${DateTime.now().microsecondsSinceEpoch}';
                      await writeDemoBookFile(
                        nextStorageKey,
                        base64Decode(existing!.fileDataBase64!),
                      );
                    }
                    final material = DemoMaterial(
                      id: existing?.id ?? '',
                      subject: subject,
                      grade: grade,
                      chapter: '',
                      title: fileName == null
                          ? '$subject $grade $type'
                          : fileName!.replaceFirst(RegExp(r'\.[^.]+$'), ''),
                      kind: type,
                      titleAm: titleAmController.text.trim().isEmpty
                          ? null
                          : titleAmController.text.trim(),
                      chapterAm: existing?.chapterAm,
                      descriptionAm: existing?.descriptionAm,
                      contentAm: existing?.contentAm,
                      content: link.isNotEmpty ? link : '',
                      fileName: link.isNotEmpty ? null : fileName,
                      fileStorageKey: nextStorageKey,
                      sourceType: link.isNotEmpty ? 'link' : 'upload',
                    );
                    if (existing == null) {
                      repository.addMaterial(material);
                    } else {
                      repository.updateMaterial(material);
                    }
                    if (existing?.fileStorageKey != null &&
                        existing!.fileStorageKey != nextStorageKey) {
                      await deleteDemoBookFile(existing.fileStorageKey!);
                    }
                    if (!dialogContext.mounted) return;
                    setState(() {
                      _selectedSubject = subject;
                      _materialSubject = subject;
                    });
                    Navigator.pop(dialogContext);
                    _message(
                      existing == null ? 'Book uploaded.' : 'Book updated.',
                    );
                  } catch (error) {
                    if (dialogContext.mounted) {
                      ScaffoldMessenger.of(dialogContext).showSnackBar(
                        SnackBar(content: Text(error.toString())),
                      );
                    }
                  }
                },
                child: Text(context.tr('Save book')),
              ),
            ],
          ),
        ),
      );
    } finally {
      linkController.dispose();
      titleAmController.dispose();
    }
  }

  Widget _uploadedBookCard(
    DemoProvider repository,
    DemoMaterial material,
  ) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xFFE7F1FF),
                child: Icon(Icons.menu_book_outlined, color: Color(0xFF1488EC)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.localizedContent(
                          material.title, material.titleAm),
                      style: Theme.of(context).textTheme.titleSmall,
                      softWrap: true,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      material.fileName == null
                          ? '${context.tr(material.grade)} • ${context.tr(material.kind)}'
                          : '${material.fileName} • ${context.tr(material.grade)}',
                      style: Theme.of(context).textTheme.bodySmall,
                      softWrap: true,
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: context.tr('Open book'),
                color: const Color(0xFF0F766E),
                onPressed: () async {
                  final opened = await _openDemoMaterial(material);
                  if (!opened && mounted) {
                    _message(context.tr('Could not open the book.'));
                  }
                },
                icon: const Icon(Icons.open_in_new),
              ),
              IconButton(
                tooltip: context.tr('Edit book'),
                color: const Color(0xFF1A66F5),
                onPressed: () => _editMaterial(material),
                icon: const Icon(Icons.edit_outlined),
              ),
              IconButton(
                tooltip: context.tr('Delete book'),
                color: const Color(0xFFDC2626),
                onPressed: () => _confirmDelete(
                  '${context.tr('Delete')} "${context.localizedContent(material.title, material.titleAm)}"?',
                  () => _deleteDemoMaterial(repository, material),
                ),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
        ),
      );

  List<Widget> _materialMetadataFields(DemoProvider repository) => [
        DropdownButtonFormField<String>(
          key: ValueKey('material-subject-$_materialSubject'),
          isExpanded: true,
          initialValue: repository.subjects.contains(_materialSubject)
              ? _materialSubject
              : repository.subjects.first,
          decoration: InputDecoration(labelText: context.tr('Subject')),
          items: repository.subjects
              .map((item) => DropdownMenuItem(
                    value: item,
                    child: Text(context.localizedSubject(item)),
                  ))
              .toList(),
          onChanged: (value) {
            if (value != null) {
              setState(() {
                _materialSubject = value;
                _selectedSubject = value;
              });
            }
          },
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<int>(
          key: ValueKey(
            'material-grade-${AppConstants.gradeLevel(_grade.text)}',
          ),
          isExpanded: true,
          initialValue: AppConstants.gradeLevel(_grade.text),
          decoration: InputDecoration(labelText: context.tr('Grade')),
          items: _teacherGrades
              .map((grade) => DropdownMenuItem<int>(
                    value: grade,
                    child: Text(AppConstants.gradeLabel(grade)),
                  ))
              .toList(),
          onChanged: (grade) {
            if (grade != null) {
              setState(
                () => _grade.text = AppConstants.gradeLabel(grade),
              );
            }
          },
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _chapter,
          decoration: InputDecoration(labelText: context.tr('Chapter')),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _chapterAm,
          decoration: InputDecoration(
            labelText: context.tr('Chapter (Amharic)'),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _title,
          decoration: InputDecoration(labelText: context.tr('Video Title')),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _titleAm,
          decoration: InputDecoration(
            labelText: context.tr('Title (Amharic)'),
          ),
        ),
      ];

  Widget _buildQuestionTab(
    DemoProvider repository,
    String assessmentType,
  ) {
    if (assessmentType == 'Quiz') return _buildQuizTab(repository);
    if (assessmentType == 'Past Exam') {
      return _buildQuizTab(repository, pastExams: true);
    }
    final questions = repository.questions
        .where((question) => question.assessmentType == assessmentType)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title:
              context.tr(assessmentType == 'Quiz' ? 'Quizzes' : 'Past Exams'),
          subtitle:
              context.tr('Create and manage chapter multiple-choice questions'),
          icon: Icons.quiz_outlined,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle(
                  context,
                  _editingQuestionId == null
                      ? '${context.tr('Create chapter')} ${context.tr(assessmentType.toLowerCase())} ${context.tr('MCQ')}'
                      : '${context.tr('Edit chapter')} ${context.tr(assessmentType.toLowerCase())} ${context.tr('MCQ')}',
                ),
                DropdownButtonFormField<String>(
                  key: ValueKey('question-subject-$_questionSubject'),
                  isExpanded: true,
                  initialValue: repository.subjects.contains(_questionSubject)
                      ? _questionSubject
                      : repository.subjects.first,
                  decoration: InputDecoration(labelText: context.tr('Subject')),
                  items: repository.subjects
                      .map((item) => DropdownMenuItem(
                            value: item,
                            child: Text(context.localizedSubject(item)),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _questionSubject = value;
                        _selectedSubject = value;
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  key: ValueKey(
                    'question-grade-${AppConstants.gradeLevel(_grade.text)}',
                  ),
                  isExpanded: true,
                  initialValue: AppConstants.gradeLevel(_grade.text),
                  decoration: InputDecoration(labelText: context.tr('Grade')),
                  items: _teacherGrades
                      .map((grade) => DropdownMenuItem<int>(
                            value: grade,
                            child: Text(AppConstants.gradeLabel(grade)),
                          ))
                      .toList(),
                  onChanged: (grade) {
                    if (grade != null) {
                      setState(
                          () => _grade.text = AppConstants.gradeLabel(grade));
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _chapter,
                  decoration: InputDecoration(labelText: context.tr('Chapter')),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _chapterAm,
                  decoration: InputDecoration(
                    labelText: context.tr('Chapter (Amharic)'),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _prompt,
                  decoration:
                      InputDecoration(labelText: context.tr('Question')),
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _promptAm,
                  decoration: InputDecoration(
                    labelText: context.tr('Question (Amharic)'),
                  ),
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 10),
                for (var index = 0; index < 4; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Column(
                      children: [
                        TextField(
                          controller: _options[index],
                          decoration: InputDecoration(
                            labelText:
                                '${context.tr('Option')} ${String.fromCharCode(65 + index)}',
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _optionsAm[index],
                          decoration: InputDecoration(
                            labelText:
                                '${context.tr('Option')} ${String.fromCharCode(65 + index)} (${context.tr('Amharic')})',
                          ),
                        ),
                      ],
                    ),
                  ),
                DropdownButtonFormField<int>(
                  key: ValueKey('question-answer-$_correctAnswer'),
                  isExpanded: true,
                  initialValue: _correctAnswer,
                  decoration:
                      InputDecoration(labelText: context.tr('Correct option')),
                  items: List.generate(
                    4,
                    (index) => DropdownMenuItem(
                      value: index,
                      child: Text(
                        '${context.tr('Option')} ${String.fromCharCode(65 + index)}',
                      ),
                    ),
                  ),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _correctAnswer = value);
                    }
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _explanation,
                  decoration:
                      InputDecoration(labelText: context.tr('Explanation')),
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _explanationAm,
                  decoration: InputDecoration(
                    labelText: context.tr('Explanation (Amharic)'),
                  ),
                  minLines: 2,
                  maxLines: 4,
                ),
                const SizedBox(height: 10),
                FilledButton.icon(
                  onPressed: () => _saveQuestion(repository, assessmentType),
                  icon: const Icon(Icons.save_outlined),
                  label: Text(
                    _editingQuestionId == null
                        ? context.tr('Save MCQ to question bank')
                        : context.tr('Update MCQ'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _sectionTitle(
          context,
          context.tr(assessmentType == 'Quiz'
              ? 'Manage quizzes'
              : 'Manage past exams'),
        ),
        if (questions.isEmpty)
          _EmptyCard(
            message: context.tr(
              'No ${assessmentType.toLowerCase()} questions have been added.',
            ),
          )
        else
          for (final question in questions)
            _questionManagementCard(repository, question),
      ],
    );
  }

  Widget _buildQuizTab(
    DemoProvider repository, {
    bool pastExams = false,
  }) {
    final visibleQuizzes = (pastExams
            ? repository.pastExams
            : repository.quizzes)
        .where((quiz) =>
            canonicalSaamepSubject(quiz.subject) == _questionSubject &&
            AppConstants.gradeLevel(quiz.grade) == _quizGrade)
        .toList()
      ..sort((first, second) => first.createdAt.compareTo(second.createdAt));
    final selectedRows =
        visibleQuizzes.where((quiz) => quiz.id == _selectedQuizId).toList();
    final selectedQuiz = selectedRows.isEmpty ? null : selectedRows.first;
    final quizQuestions = selectedQuiz == null
        ? const <DemoQuestion>[]
        : repository.questions
            .where((question) => question.quizId == selectedQuiz.id)
            .toList();

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: context.tr(pastExams ? 'Past Exams' : 'Quizzes'),
          subtitle: pastExams
              ? context.tr(
                  'Create ministry assessments, manage manual MCQs, and upload exam papers')
              : context.tr(
                  'Create, publish, and manage timed multiple-choice quizzes'),
          icon: pastExams ? Icons.history_edu_outlined : Icons.quiz_outlined,
        ),
        const SizedBox(height: 16),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle(
                  context,
                  context
                      .tr(pastExams ? 'Filter Past Exams' : 'Filter quizzes'),
                ),
                DropdownButtonFormField<String>(
                  key: ValueKey('managed-quiz-subject-$_questionSubject'),
                  isExpanded: true,
                  initialValue: _questionSubject,
                  decoration: InputDecoration(labelText: context.tr('Subject')),
                  items: repository.subjects
                      .map((subject) => DropdownMenuItem(
                            value: subject,
                            child: Text(context.localizedSubject(subject)),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _questionSubject = value;
                        _selectedSubject = value;
                        _selectedQuizId = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  key: ValueKey('managed-quiz-grade-$_quizGrade'),
                  isExpanded: true,
                  initialValue: _quizGrade,
                  decoration: InputDecoration(labelText: context.tr('Grade')),
                  items: const [7, 8]
                      .map((grade) => DropdownMenuItem(
                            value: grade,
                            child: Text('${context.tr('Grade')} $grade'),
                          ))
                      .toList(),
                  onChanged: (grade) {
                    if (grade != null) {
                      setState(() {
                        _quizGrade = grade;
                        _selectedQuizId = null;
                      });
                    }
                  },
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: () => _openManagedQuizDialog(
                      repository,
                      examType: pastExams ? 'PAST_EXAM' : 'CHAPTER_QUIZ',
                    ),
                    icon: const Icon(Icons.add),
                    label: Text(
                      context.tr(pastExams
                          ? 'Create New Past Exam'
                          : 'Create New Quiz'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        _sectionTitle(
          context,
          '${context.tr(pastExams ? 'Past Exams' : 'Quizzes')} for ${context.localizedSubject(_questionSubject)} • ${context.tr('Grade')} $_quizGrade',
        ),
        if (visibleQuizzes.isEmpty)
          _EmptyCard(
            message: pastExams
                ? 'No Past Exams have been created for this grade.'
                : 'No quizzes have been created for this grade.',
          )
        else
          for (final quiz in visibleQuizzes)
            Card(
              color: Colors.white,
              child: ListTile(
                title: Text(
                  context.localizedContent(quiz.title, quiz.titleAm),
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
                      _quizMetadataBadge(
                          context.localizedSubject(quiz.subject)),
                      _quizMetadataBadge(context.tr(quiz.grade)),
                      _quizMetadataBadge(
                        pastExams
                            ? quiz.examYear == null
                                ? context.localizedContent(
                                    quiz.chapter, quiz.chapterAm)
                                : context.localizedExamYear(quiz.examYear!)
                            : context.localizedContent(
                                quiz.chapter, quiz.chapterAm),
                      ),
                      _quizMetadataBadge(
                          '${quiz.durationMinutes} ${context.tr('min')}'),
                      _quizMetadataBadge(
                        '${repository.questions.where((question) => question.quizId == quiz.id).length} ${context.tr('questions')}',
                      ),
                      _quizMetadataBadge(
                        context.tr(quiz.isPublished ? 'Published' : 'Draft'),
                      ),
                    ],
                  ),
                ),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: pastExams
                          ? context.tr('Manage Past Exam questions')
                          : context.tr('Manage questions'),
                      color: const Color(0xFF1F2937),
                      onPressed: () => setState(() {
                        _selectedQuizId = quiz.id;
                        _editingQuizId = null;
                        _editingQuizQuestionId = null;
                        _clearManagedQuizQuestionFields();
                      }),
                      icon: const Icon(Icons.list_alt),
                    ),
                    IconButton(
                      tooltip: context
                          .tr(pastExams ? 'Edit Past Exam' : 'Edit quiz'),
                      color: const Color(0xFF1F2937),
                      onPressed: () => _editManagedQuiz(repository, quiz),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: context
                          .tr(pastExams ? 'Delete Past Exam' : 'Delete quiz'),
                      color: const Color(0xFFB91C1C),
                      onPressed: () => _confirmDelete(
                        '${context.tr('Delete')} "${context.localizedContent(quiz.title, quiz.titleAm)}" ${context.tr('and its questions')}?',
                        () => repository.deleteQuiz(quiz.id),
                      ),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
        if (selectedQuiz != null) ...[
          const SizedBox(height: 14),
          _sectionTitle(context,
              '${context.tr('Manage Questions')} • ${context.localizedContent(selectedQuiz.title, selectedQuiz.titleAm)}'),
          Card(
            color: Colors.white,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _quizPrompt,
                    decoration:
                        InputDecoration(labelText: context.tr('Question Text')),
                    minLines: 2,
                    maxLines: 4,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _quizPromptAm,
                    decoration: InputDecoration(
                      labelText: context.tr('Question (Amharic)'),
                    ),
                    minLines: 2,
                    maxLines: 4,
                  ),
                  const SizedBox(height: 8),
                  for (var index = 0; index < 4; index++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        children: [
                          TextField(
                            controller: _quizOptions[index],
                            decoration: InputDecoration(
                              labelText:
                                  '${context.tr('Option')} ${String.fromCharCode(65 + index)}',
                            ),
                          ),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _quizOptionsAm[index],
                            decoration: InputDecoration(
                              labelText:
                                  '${context.tr('Option')} ${String.fromCharCode(65 + index)} (${context.tr('Amharic')})',
                            ),
                          ),
                        ],
                      ),
                    ),
                  DropdownButtonFormField<int>(
                    key: ValueKey('managed-answer-$_quizCorrectAnswer'),
                    initialValue: _quizCorrectAnswer,
                    decoration: InputDecoration(
                        labelText: context.tr('Correct answer')),
                    items: List.generate(
                      4,
                      (index) => DropdownMenuItem(
                        value: index,
                        child: Text(String.fromCharCode(65 + index)),
                      ),
                    ),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _quizCorrectAnswer = value);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _quizExplanation,
                    decoration: InputDecoration(
                      labelText: context.tr('Explanation'),
                    ),
                    minLines: 2,
                    maxLines: 4,
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _quizExplanationAm,
                    decoration: InputDecoration(
                      labelText: context.tr('Explanation (Amharic)'),
                    ),
                    minLines: 2,
                    maxLines: 4,
                  ),
                  const SizedBox(height: 10),
                  FilledButton.icon(
                    onPressed: () =>
                        _saveManagedQuizQuestion(repository, selectedQuiz),
                    icon: const Icon(Icons.save_outlined),
                    label: Text(
                      _editingQuizQuestionId == null
                          ? context.tr('Add question')
                          : context.tr('Update question'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (quizQuestions.isEmpty)
            _EmptyCard(
              message: pastExams
                  ? context.tr(
                      'Add at least one MCQ before publishing this Past Exam.')
                  : context
                      .tr('Add at least one MCQ before publishing this quiz.'),
            )
          else
            for (final question in quizQuestions)
              _managedQuizQuestionCard(repository, selectedQuiz, question),
        ],
        if (pastExams) ...[
          const SizedBox(height: 18),
          _buildPastExamPapers(repository),
        ],
      ],
    );
  }

  Widget _managedQuizQuestionCard(
    DemoProvider repository,
    DemoQuiz quiz,
    DemoQuestion question,
  ) =>
      Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.localizedContent(question.prompt, question.promptAm),
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontWeight: FontWeight.w700,
                ),
                softWrap: true,
              ),
              const SizedBox(height: 4),
              for (var index = 0; index < question.options.length; index++)
                Text(
                  '${String.fromCharCode(65 + index)}. ${context.localizedContent(question.options[index], question.optionsAm != null && index < question.optionsAm!.length ? question.optionsAm![index] : null)}'
                  '${index == question.correctIndex ? ' • ${context.tr('Correct answer')}' : ''}',
                  style: const TextStyle(color: Color(0xFF374151)),
                  softWrap: true,
                ),
              if (question.explanation.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${context.tr('Explanation')}: ${context.localizedContent(question.explanation, question.explanationAm)}',
                  style: const TextStyle(color: Color(0xFF374151)),
                  softWrap: true,
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: () => setState(() {
                      _selectedQuizId = quiz.id;
                      _editingQuizQuestionId = question.id;
                      _quizPrompt.text = question.prompt;
                      _quizPromptAm.text = question.promptAm ?? '';
                      _quizCorrectAnswer = question.correctIndex;
                      _quizExplanation.text = question.explanation;
                      _quizExplanationAm.text = question.explanationAm ?? '';
                      for (var index = 0;
                          index < _quizOptions.length;
                          index++) {
                        _quizOptions[index].text =
                            index < question.options.length
                                ? question.options[index]
                                : '';
                        _quizOptionsAm[index].text =
                            question.optionsAm != null &&
                                    index < question.optionsAm!.length
                                ? question.optionsAm![index]
                                : '';
                      }
                    }),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(context.tr('Edit')),
                  ),
                  TextButton.icon(
                    onPressed: () => _confirmDelete(
                      quiz.examType == 'PAST_EXAM'
                          ? context.tr('Delete this Past Exam question?')
                          : context.tr('Delete this quiz question?'),
                      () {
                        if (_editingQuizQuestionId == question.id) {
                          _editingQuizQuestionId = null;
                          _clearManagedQuizQuestionFields();
                        }
                        repository.deleteQuestion(question.id);
                        _message(quiz.examType == 'PAST_EXAM'
                            ? context.tr('Past Exam question deleted.')
                            : context.tr('Quiz question deleted.'));
                      },
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(context.tr('Delete')),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _buildPastExamPapers(DemoProvider repository) {
    final papers = repository.materials
        .where((material) =>
            material.kind == 'Past Exam' &&
            material.subject == _questionSubject &&
            AppConstants.gradeLevel(material.grade) == _quizGrade)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(context, context.tr('Past Exam Papers')),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => _showPastExamPaperEditor(repository),
            icon: const Icon(Icons.upload_file),
            label: Text(context.tr('Upload PDF / Word')),
          ),
        ),
        if (papers.isEmpty)
          _EmptyCard(
              message: context.tr('No Past Exam papers have been uploaded.'))
        else
          for (final paper in papers)
            Card(
              color: Colors.white,
              child: ListTile(
                title: Text(
                  context.localizedContent(paper.title, paper.titleAm),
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
                      _quizMetadataBadge(
                          context.localizedSubject(paper.subject)),
                      _quizMetadataBadge(context.tr(paper.grade)),
                      _quizMetadataBadge(
                        paper.examYear == null
                            ? context.localizedContent(
                                paper.chapter, paper.chapterAm)
                            : context.localizedExamYear(paper.examYear!),
                      ),
                      _quizMetadataBadge(
                        paper.fileName?.split('.').last.toUpperCase() ??
                            'PDF / Word',
                      ),
                    ],
                  ),
                ),
                trailing: Wrap(
                  children: [
                    IconButton(
                      tooltip: context.tr('Open / download paper'),
                      onPressed: () async {
                        final opened = await _openDemoMaterial(paper);
                        if (!opened && mounted) {
                          _message(context
                              .tr('Could not open the Past Exam paper.'));
                        }
                      },
                      icon: const Icon(Icons.open_in_new),
                    ),
                    IconButton(
                      tooltip: context.tr('Replace Past Exam paper'),
                      onPressed: () => _showPastExamPaperEditor(
                        repository,
                        existing: paper,
                      ),
                      icon: const Icon(Icons.edit_outlined),
                    ),
                    IconButton(
                      tooltip: context.tr('Delete Past Exam paper'),
                      onPressed: () => _confirmDelete(
                        '${context.tr('Delete')} "${context.localizedContent(paper.title, paper.titleAm)}"?',
                        () async {
                          repository.deleteMaterial(paper.id);
                          if (paper.fileStorageKey != null) {
                            await deleteDemoBookFile(paper.fileStorageKey!);
                          }
                        },
                      ),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }

  Future<void> _showPastExamPaperEditor(
    DemoProvider repository, {
    DemoMaterial? existing,
  }) async {
    var subject = existing?.subject ?? _questionSubject;
    var grade = AppConstants.gradeLabel(8);
    var fileName = existing?.fileName;
    var storageKey = existing?.fileStorageKey;
    PickedMaterialFile? pickedFile;
    var examYear = existing?.examYear ?? saamepPastExamYears.first;
    final titleAmController = TextEditingController(
      text: existing?.titleAm ?? '',
    );
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existing == null
              ? context.tr('Upload Past Exam Paper')
              : context.tr('Replace Past Exam Paper')),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: subject,
                    decoration:
                        InputDecoration(labelText: context.tr('Subject')),
                    items: repository.subjects
                        .map((item) => DropdownMenuItem(
                              value: item,
                              child: Text(context.localizedSubject(item)),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => subject = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: 8,
                    decoration: InputDecoration(labelText: context.tr('Grade')),
                    items: const [8]
                        .map((value) => DropdownMenuItem(
                              value: value,
                              child: Text('${context.tr('Grade')} $value'),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(
                          () => grade = AppConstants.gradeLabel(value),
                        );
                      }
                    },
                  ),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: examYear,
                    decoration:
                        InputDecoration(labelText: context.tr('Exam year')),
                    items: saamepPastExamYears
                        .map((year) => DropdownMenuItem(
                              value: year,
                              child: Text(context.localizedExamYear(year)),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() => examYear = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: titleAmController,
                    decoration: InputDecoration(
                      labelText: context.tr('Title (Amharic)'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(fileName ?? context.tr('No file selected')),
                  OutlinedButton.icon(
                    onPressed: () async {
                      try {
                        final selected = await pickMaterialFile();
                        if (selected != null && dialogContext.mounted) {
                          setDialogState(() {
                            pickedFile = selected;
                            fileName = selected.name;
                          });
                        }
                      } on FormatException catch (error) {
                        if (dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(content: Text(error.message)),
                          );
                        }
                      }
                    },
                    icon: const Icon(Icons.upload_file),
                    label: Text(context.tr('Upload PDF / Word')),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () async {
                if (pickedFile == null && storageKey == null) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content:
                          Text(context.tr('Please fill all required fields')),
                    ),
                  );
                  return;
                }
                try {
                  final previousStorageKey = existing?.fileStorageKey;
                  if (pickedFile != null) {
                    final replacementKey =
                        'demo-past-exam-${DateTime.now().microsecondsSinceEpoch}';
                    await writeDemoBookFile(replacementKey, pickedFile!.bytes);
                    storageKey = replacementKey;
                  }
                  final paper = DemoMaterial(
                    id: existing?.id ?? '',
                    subject: subject,
                    grade: grade,
                    examYear: examYear,
                    chapter: examYear,
                    title: existing?.title ?? '$examYear Past Exam Paper',
                    kind: 'Past Exam',
                    content: '',
                    titleAm: titleAmController.text.trim().isEmpty
                        ? null
                        : titleAmController.text.trim(),
                    chapterAm: existing?.chapterAm,
                    description: existing?.description,
                    descriptionAm: existing?.descriptionAm,
                    contentAm: existing?.contentAm,
                    fileName: fileName,
                    fileStorageKey: storageKey,
                  );
                  if (existing == null) {
                    repository.addMaterial(paper);
                  } else {
                    repository.updateMaterial(paper);
                  }
                  if (pickedFile != null &&
                      previousStorageKey != null &&
                      previousStorageKey != storageKey) {
                    await deleteDemoBookFile(previousStorageKey);
                  }
                  if (!dialogContext.mounted) return;
                  Navigator.pop(dialogContext);
                  _message(context.tr('Past Exam paper saved.'));
                } catch (error) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(content: Text(error.toString())),
                    );
                  }
                }
              },
              child: Text(context.tr('Save paper')),
            ),
          ],
        ),
      ),
    );
    titleAmController.dispose();
  }

  Widget _buildVideosTab(DemoProvider repository) {
    final videos = repository.materials
        .where((material) =>
            _isVideoMaterial(material) &&
            material.subject == _materialSubject &&
            material.grade == _grade.text)
        .toList();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: context.tr('Videos'),
          subtitle:
              context.tr('Add and manage validated YouTube video lessons'),
          icon: Icons.play_circle_outline,
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle(
                  context,
                  _editingMaterialId == null
                      ? context.tr('Add YouTube Video')
                      : context.tr('Edit YouTube Video'),
                ),
                ..._materialMetadataFields(repository),
                const SizedBox(height: 10),
                TextField(
                  controller: _content,
                  decoration: InputDecoration(
                    labelText: context.tr(_materialKind == 'Material'
                        ? 'Study material content'
                        : 'YouTube URL'),
                    hintText: _materialKind == 'Material'
                        ? null
                        : 'https://www.youtube.com/watch?v=...',
                  ),
                  minLines: 1,
                  maxLines: _materialKind == 'Material' ? 6 : 2,
                ),
                if (_materialKind == 'Material') ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: _contentAm,
                    decoration: InputDecoration(
                      labelText: context.tr('Study material content (Amharic)'),
                    ),
                    minLines: 2,
                    maxLines: 6,
                  ),
                ],
                const SizedBox(height: 10),
                TextField(
                  controller: _videoDescription,
                  decoration:
                      InputDecoration(labelText: context.tr('Description')),
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _videoDescriptionAm,
                  decoration: InputDecoration(
                    labelText: context.tr('Description (Amharic)'),
                  ),
                  minLines: 1,
                  maxLines: 3,
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _videoDuration,
                  decoration: InputDecoration(
                    labelText: context.tr('Duration (seconds, optional)'),
                  ),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: () {
                    if (_materialKind != 'Material') {
                      _materialKind = 'Video URL';
                    }
                    _saveMaterial(repository);
                  },
                  icon: const Icon(Icons.add),
                  label: Text(
                    _editingMaterialId == null
                        ? context.tr('+ Add YouTube Video')
                        : context.tr('Update YouTube Video'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        _sectionTitle(context, context.tr('Uploaded Videos')),
        if (videos.isEmpty)
          _EmptyCard(message: context.tr('No video lessons have been added.'))
        else
          for (final video in videos)
            _materialManagementCard(repository, video),
      ],
    );
  }

  bool _isBookMaterialType(String kind) => const {
        'Textbook',
        'Recommendation Book',
        'Reference Book',
        'PDF Notes',
        'Curriculum Material',
      }.contains(kind);

  bool _isVideoMaterial(DemoMaterial material) =>
      _isDemoVideoMaterial(material);

  Widget _materialManagementCard(
    DemoProvider repository,
    DemoMaterial material, {
    bool showFileName = false,
  }) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.localizedContent(material.title, material.titleAm),
                style: Theme.of(context).textTheme.titleMedium,
                softWrap: true,
              ),
              const SizedBox(height: 4),
              Text(
                '${context.localizedSubject(material.subject)} • ${context.tr(material.grade)} • ${context.localizedContent(material.chapter, material.chapterAm)} • ${context.tr(material.kind)}',
                softWrap: true,
              ),
              if (showFileName) ...[
                const SizedBox(height: 4),
                Text(
                    '${context.tr('File')}: ${material.fileName ?? context.tr('Not available')}'),
              ],
              if (_isVideoMaterial(material)) ...[
                const SizedBox(height: 4),
                if (material.thumbnailUrl != null)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      material.thumbnailUrl!,
                      height: 150,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const SizedBox(
                        height: 80,
                        child: Center(child: Icon(Icons.play_circle_outline)),
                      ),
                    ),
                  ),
                SelectableText(
                  context.localizedContent(
                      material.content, material.contentAm),
                ),
                if (material.description?.isNotEmpty == true)
                  Text(
                    context.localizedContent(
                      material.description!,
                      material.descriptionAm,
                    ),
                  ),
                if (material.durationSeconds != null)
                  Text(
                    '${context.tr('Duration')}: ${material.durationSeconds} ${context.tr('seconds')}',
                  ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  if (_isVideoMaterial(material))
                    FilledButton.icon(
                      onPressed: () => _showDemoVideoPlayer(context, material),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(context.tr('Watch / Preview')),
                    ),
                  TextButton.icon(
                    onPressed: () => _editMaterial(material),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(context.tr('Edit')),
                  ),
                  TextButton.icon(
                    onPressed: () => _confirmDelete(
                      '${context.tr('Delete')} "${context.localizedContent(material.title, material.titleAm)}"?',
                      () async {
                        if (_editingMaterialId == material.id) {
                          _cancelMaterialEdit();
                        }
                        await _deleteDemoMaterial(repository, material);
                      },
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(context.tr('Delete')),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _questionManagementCard(
    DemoProvider repository,
    DemoQuestion question,
  ) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.localizedContent(question.prompt, question.promptAm),
                style: Theme.of(context).textTheme.titleMedium,
                softWrap: true,
              ),
              const SizedBox(height: 4),
              Text(
                '${context.localizedSubject(question.subject)} • ${context.tr(question.grade)} • ${context.localizedContent(question.chapter, question.chapterAm)}',
                softWrap: true,
              ),
              const SizedBox(height: 6),
              for (var index = 0; index < question.options.length; index++)
                Text(
                  '${context.tr('Option')} ${String.fromCharCode(65 + index)}: ${context.localizedContent(question.options[index], question.optionsAm != null && index < question.optionsAm!.length ? question.optionsAm![index] : null)}'
                  '${index == question.correctIndex ? ' • ${context.tr('Correct answer')}' : ''}',
                  softWrap: true,
                ),
              if (question.explanation.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${context.tr('Explanation')}: ${context.localizedContent(question.explanation, question.explanationAm)}',
                  softWrap: true,
                ),
              ],
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  TextButton.icon(
                    onPressed: () => _editQuestion(question),
                    icon: const Icon(Icons.edit_outlined),
                    label: Text(context.tr('Edit')),
                  ),
                  TextButton.icon(
                    onPressed: () => _confirmDelete(
                      context.tr('Delete this question?'),
                      () {
                        if (_editingQuestionId == question.id) {
                          _cancelQuestionEdit();
                        }
                        repository.deleteQuestion(question.id);
                        _message(context.tr('Question deleted.'));
                      },
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: Text(context.tr('Delete')),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _buildStudents(
    DemoProvider repository,
    List<DemoAccount> students,
  ) {
    final sections = <String>{'All'};
    for (final student in students) {
      final section = _sectionFor(student);
      if (section != null) sections.add(section);
    }
    final visibleStudents = students.where((student) {
      final query = _studentSearch.toLowerCase();
      final matchesSearch =
          student.user.fullName.toLowerCase().contains(query) ||
              student.user.username.toLowerCase().contains(query) ||
              student.user.id.toLowerCase().contains(query);
      if (!matchesSearch) return false;
      if (_studentGradeFilter != 'All' &&
          _teacherStudentGrade(student.gradeSection) !=
              _studentGradeFilter.toLowerCase()) {
        return false;
      }
      if (_studentSection != 'All') {
        if (_sectionFor(student) != _studentSection) return false;
      }
      final average = _studentAverage(repository, student);
      if (_studentRiskFilter == 'At-Risk (< 50%)') {
        return average != null && average < 50;
      }
      if (_studentRiskFilter == 'Good (50-79%)') {
        return average != null && average >= 50 && average < 80;
      }
      if (_studentRiskFilter == 'Excellent (80%+)') {
        return average != null && average >= 80;
      }
      return true;
    }).toList(growable: false);
    final grade8Count = students
        .where((student) =>
            _teacherStudentGrade(student.gradeSection) == 'grade 8')
        .length;
    final atRiskCount = students.where((student) {
      final average = _studentAverage(repository, student);
      return average != null && average < 50;
    }).length;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
      children: [
        _WelcomeCard(
          title: context.tr('Students • MAU Community School'),
          subtitle: context.tr('Monitor Grade 8 student performance'),
          icon: Icons.groups_outlined,
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _studentSummaryCard(
                context.tr('Active students'),
                '${students.length}',
                Icons.groups_outlined,
                const Color(0xFF1D4ED8)),
            _studentSummaryCard(context.tr('Grade 8'), '$grade8Count',
                Icons.school_outlined, const Color(0xFF0369A1)),
            _studentSummaryCard(context.tr('At-Risk (< 50%)'), '$atRiskCount',
                Icons.warning_amber_rounded, const Color(0xFFB91C1C)),
          ],
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _studentSearchController,
          decoration: InputDecoration(
            labelText: context.tr('Search by student name, username, or ID'),
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _studentSearch = value.trim()),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            SizedBox(
              width: 190,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _studentGradeFilter,
                decoration: InputDecoration(labelText: context.tr('Grade')),
                items: const ['All', 'Grade 8']
                    .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(context.tr(value)),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _studentGradeFilter = value);
                  }
                },
              ),
            ),
            SizedBox(
              width: 150,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _studentSection,
                decoration: InputDecoration(labelText: context.tr('Section')),
                items: sections
                    .map((section) => DropdownMenuItem(
                          value: section,
                          child: Text(context.tr(section)),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _studentSection = value);
                },
              ),
            ),
            SizedBox(
              width: 220,
              child: DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _studentRiskFilter,
                decoration: InputDecoration(labelText: context.tr('Status')),
                items: const [
                  'All',
                  'At-Risk (< 50%)',
                  'Good (50-79%)',
                  'Excellent (80%+)',
                ]
                    .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(context.tr(value)),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _studentRiskFilter = value);
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _sectionTitle(
            context, '${visibleStudents.length} ${context.tr('students')}'),
        if (visibleStudents.isEmpty)
          _EmptyCard(
            message: context.tr('No students match the selected filters.'),
          )
        else
          for (final student in visibleStudents)
            _performanceCard(repository, student),
      ],
    );
  }

  Widget _studentSummaryCard(
    String label,
    String value,
    IconData icon,
    Color color,
  ) =>
      SizedBox(
        width: 210,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.1),
                  foregroundColor: color,
                  child: Icon(icon),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr(label),
                          style: const TextStyle(fontSize: 12)),
                      Text(value,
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

  double? _studentAverage(DemoProvider repository, DemoAccount student) {
    final results = repository.resultsFor(student.user.username);
    if (results.isEmpty) return null;
    return results.fold<int>(0, (total, result) => total + result.percentage) /
        results.length;
  }

  String? _sectionFor(DemoAccount student) {
    final match = RegExp(
      r'(?:section\s*|[-/]\s*|\s+)([A-Za-z])\s*$',
      caseSensitive: false,
    ).firstMatch(student.gradeSection ?? '');
    return match?.group(1)?.toUpperCase();
  }

  String _teacherStudentGrade(String? gradeSection) {
    final value = gradeSection ?? '';
    final namedGrade =
        RegExp(r'\b(?:grade|year)\s*8\b', caseSensitive: false).hasMatch(value);
    final compactGrade =
        RegExp(r'^\s*8(?:\s*[-/]\s*[a-z])?\s*$', caseSensitive: false)
            .hasMatch(value);
    return namedGrade || compactGrade ? 'grade 8' : '';
  }

  Widget _buildAnalytics(
    DemoProvider repository,
    List<DemoAccount> students,
  ) {
    final studentsByUsername = {
      for (final student in students) student.user.username: student,
    };
    final quizzesById = {
      for (final quiz in [...repository.quizzes, ...repository.pastExams])
        quiz.id: quiz,
    };
    final attempts = <_DemoAnalyticsAttempt>[];
    for (final student in students) {
      for (final result in repository.resultsFor(student.user.username)) {
        final quizId = result.quizId;
        final quiz = quizId == null ? null : quizzesById[quizId];
        final subject = canonicalSaamepSubject(result.subject);
        final grade = _demoGrade(quiz?.grade ?? student.gradeSection);
        final isPastExam = result.assessmentType == 'Past Exam' ||
            quiz?.examType == 'PAST_EXAM';
        final chapter = result.weakChapters.firstOrNull ??
            quiz?.chapter ??
            result.quizTitle ??
            'General';
        if (_analyticsSubjectFilter != 'All Subjects' &&
            subject != _analyticsSubjectFilter) {
          continue;
        }
        if (_analyticsGradeFilter != 'All' &&
            grade != _demoGrade(_analyticsGradeFilter)) {
          continue;
        }
        if ((_analyticsAssessmentFilter == 'Quizzes' && isPastExam) ||
            (_analyticsAssessmentFilter == 'Past Exams' && !isPastExam)) {
          continue;
        }
        attempts.add(_DemoAnalyticsAttempt(
          student: student,
          result: result,
          subject: subject,
          chapter: chapter,
          isPastExam: isPastExam,
        ));
      }
    }

    final groupedAttempts = <String, List<_DemoAnalyticsAttempt>>{};
    for (final attempt in attempts) {
      groupedAttempts
          .putIfAbsent(attempt.student.user.username, () => [])
          .add(attempt);
    }
    final summaries = groupedAttempts.entries.map((entry) {
      final student = studentsByUsername[entry.key]!;
      final average = entry.value
              .map((attempt) => attempt.result.percentage)
              .fold<int>(0, (total, score) => total + score) /
          entry.value.length;
      final weakest = entry.value.reduce((left, right) =>
          left.result.percentage <= right.result.percentage ? left : right);
      return (
        student: student,
        attempts: entry.value,
        average: average,
        weakest: weakest,
      );
    }).toList();
    final topPerformers = summaries.where((item) => item.average >= 80).toList()
      ..sort((left, right) => right.average.compareTo(left.average));
    final atRisk = summaries.where((item) => item.average < 50).toList()
      ..sort((left, right) => left.average.compareTo(right.average));
    final classAverage = attempts.isEmpty
        ? null
        : attempts
                .map((attempt) => attempt.result.percentage)
                .fold<int>(0, (total, score) => total + score) /
            attempts.length;
    final excellentCount =
        attempts.where((attempt) => attempt.result.percentage >= 80).length;
    final goodCount = attempts
        .where((attempt) =>
            attempt.result.percentage >= 50 && attempt.result.percentage < 80)
        .length;
    final atRiskAttemptCount =
        attempts.where((attempt) => attempt.result.percentage < 50).length;
    final chapterGroups = <String, List<_DemoAnalyticsAttempt>>{};
    for (final attempt in attempts) {
      chapterGroups
          .putIfAbsent('${attempt.subject}|${attempt.chapter}', () => [])
          .add(attempt);
    }
    final chapterBreakdown = chapterGroups.entries.map((entry) {
      final scores = entry.value
          .map((attempt) => attempt.result.percentage)
          .toList(growable: false);
      return (
        label: entry.key.substring(entry.key.indexOf('|') + 1),
        subject: entry.value.first.subject,
        average: scores.fold<int>(0, (total, score) => total + score) /
            scores.length,
        count: scores.length,
      );
    }).toList()
      ..sort((left, right) => left.average.compareTo(right.average));

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: context.tr('Performance analytics'),
          subtitle: context
              .tr('Live assessment outcomes and targeted student support'),
          icon: Icons.insights_outlined,
        ),
        const SizedBox(height: 16),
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
                    initialValue: _analyticsSubjectFilter,
                    decoration:
                        InputDecoration(labelText: context.tr('Subject')),
                    items: [
                      DropdownMenuItem(
                        value: 'All Subjects',
                        child: Text(context.tr('All Subjects')),
                      ),
                      ...repository.subjects.map((subject) => DropdownMenuItem(
                          value: subject,
                          child: Text(context.localizedSubject(subject)))),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _analyticsSubjectFilter = value);
                      }
                    },
                  ),
                ),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _analyticsGradeFilter,
                    decoration: InputDecoration(labelText: context.tr('Grade')),
                    items: [
                      DropdownMenuItem(
                          value: 'All', child: Text(context.tr('All'))),
                      DropdownMenuItem(
                          value: 'Grade 8', child: Text(context.tr('Grade 8'))),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _analyticsGradeFilter = value);
                      }
                    },
                  ),
                ),
                SizedBox(
                  width: 180,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _analyticsAssessmentFilter,
                    decoration: InputDecoration(
                        labelText: context.tr('Assessment Type')),
                    items: [
                      DropdownMenuItem(
                          value: 'All', child: Text(context.tr('All'))),
                      DropdownMenuItem(
                          value: 'Quizzes', child: Text(context.tr('Quizzes'))),
                      DropdownMenuItem(
                          value: 'Past Exams',
                          child: Text(context.tr('Past Exams'))),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _analyticsAssessmentFilter = value);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _MetricCard(
              label: context.tr('Class Average'),
              value: classAverage == null ? '—' : '${classAverage.round()}%',
            ),
            _MetricCard(
              label: context.tr('Total Attempts'),
              value: '${attempts.length}',
            ),
            _MetricCard(
              label: context.tr('Top Performers'),
              value: '${topPerformers.length}',
            ),
            _MetricCard(
                label: context.tr('At-Risk (< 50%)'),
                value: '${atRisk.length}'),
          ],
        ),
        const SizedBox(height: 18),
        _sectionTitle(context, context.tr('Mastery distribution')),
        if (attempts.isEmpty)
          _EmptyCard(
            message: context
                .tr('No quiz or past-exam attempts match these filters yet.'),
          )
        else
          _masteryDistribution(
            total: attempts.length,
            excellent: excellentCount,
            good: goodCount,
            atRisk: atRiskAttemptCount,
          ),
        const SizedBox(height: 14),
        _sectionTitle(context, context.tr('Chapter & past-exam mastery')),
        if (chapterBreakdown.isEmpty)
          _EmptyCard(
              message: context.tr('Chapter performance will appear here.'))
        else
          for (final chapter in chapterBreakdown) _analyticsChapterBar(chapter),
        const SizedBox(height: 14),
        _sectionTitle(context, context.tr('At-Risk Students (< 50%)')),
        if (atRisk.isEmpty)
          _EmptyCard(message: context.tr('No students are currently At-Risk.'))
        else
          for (final summary in atRisk)
            _analyticsAtRiskCard(repository, summary),
        const SizedBox(height: 14),
        _sectionTitle(context, context.tr('Top Performers')),
        if (topPerformers.isEmpty)
          _EmptyCard(
              message: context.tr('No students have an average of 80% yet.'))
        else
          for (final summary in topPerformers.take(10))
            Card(
              color: Colors.white,
              child: ListTile(
                leading: const Icon(
                  Icons.emoji_events_outlined,
                  color: Color(0xFF0D9457),
                ),
                title: Text(
                  summary.student.user.fullName,
                  style: const TextStyle(
                    color: Color(0xFF172033),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  '@${summary.student.user.username} • ${context.tr(summary.student.gradeSection ?? 'Grade not set')} • ${summary.attempts.length} ${context.tr('attempts')}',
                ),
                trailing: Text(
                  '${summary.average.round()}%',
                  style: const TextStyle(
                    color: Color(0xFF0D9457),
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _masteryDistribution({
    required int total,
    required int excellent,
    required int good,
    required int atRisk,
  }) {
    final buckets = [
      ('Excellent (>= 80%)', excellent, const Color(0xFF0D9457)),
      ('Good (50-79%)', good, const Color(0xFF2468F2)),
      ('At-Risk (< 50%)', atRisk, const Color(0xFFDC2626)),
    ];
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            for (final bucket in buckets) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      context.tr(bucket.$1),
                      style: const TextStyle(
                        color: Color(0xFF172033),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text('${bucket.$2}'),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(
                value: total == 0 ? 0 : bucket.$2 / total,
                minHeight: 9,
                color: bucket.$3,
                backgroundColor: const Color(0xFFE5E7EB),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _analyticsChapterBar(
    ({String label, String subject, double average, int count}) chapter,
  ) {
    return Card(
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
                    '${context.localizedSubject(chapter.subject)} • ${context.localizedContent(chapter.label)}',
                    style: const TextStyle(
                      color: Color(0xFF172033),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                    '${chapter.average.round()}% • ${chapter.count} ${context.tr('attempts')}'),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: (chapter.average / 100).clamp(0.0, 1.0),
              minHeight: 8,
              color: chapter.average < 50
                  ? const Color(0xFFDC2626)
                  : const Color(0xFF2468F2),
              backgroundColor: const Color(0xFFE5E7EB),
            ),
          ],
        ),
      ),
    );
  }

  Widget _analyticsAtRiskCard(
    DemoProvider repository,
    ({
      DemoAccount student,
      List<_DemoAnalyticsAttempt> attempts,
      double average,
      _DemoAnalyticsAttempt weakest,
    }) summary,
  ) {
    final student = summary.student;
    final weak = summary.weakest;
    final hasPlan = repository.plansFor(student.user.username).any(
          (plan) =>
              plan.subject == weak.subject &&
              plan.weakChapters.contains(weak.chapter),
        );
    return Card(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              student.user.fullName,
              style: const TextStyle(
                color: Color(0xFF172033),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '@${student.user.username} • ${context.tr(student.gradeSection ?? 'Grade not set')} • ${context.localizedSubject(weak.subject)} • ${context.tr(weak.isPastExam ? 'Past Exam' : 'Quiz')}: ${_localizedDemoResultTitle(context, repository, weak.result)}',
              style: const TextStyle(color: Color(0xFF4B5563)),
            ),
            Text(
              '${context.tr('Weak chapter')}: ${context.localizedContent(weak.chapter)} • ${weak.result.percentage}% ${context.tr('assessment score')} • ${summary.average.round()}% ${context.tr('average')} • ${summary.attempts.length} ${context.tr('attempts')} • ${context.tr('Study plan')} ${context.tr(hasPlan ? 'assigned' : 'not assigned')}',
              style: const TextStyle(color: Color(0xFF4B5563)),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: () => _createAnalyticsStudyPlan(
                  repository,
                  student,
                  weak.subject,
                  weak.chapter,
                ),
                icon: const Icon(Icons.playlist_add_check_circle_outlined),
                label: Text(context.tr(hasPlan
                    ? 'Generate Another Study Plan (UC-06)'
                    : 'Generate Study Plan (UC-06)')),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createAnalyticsStudyPlan(
    DemoProvider repository,
    DemoAccount student,
    String subject,
    String chapter,
  ) async {
    final duration = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Generate personalized study plan')),
        content: Text(context.tr('Choose a remediation plan duration.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, 3),
            child: Text(context.tr('3 days')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 7),
            child: Text(context.tr('7 days')),
          ),
        ],
      ),
    );
    if (duration == null || !mounted) return;
    final grade = _demoGrade(student.gradeSection);
    final resources = repository.materials
        .where((material) =>
            canonicalSaamepSubject(material.subject) == subject &&
            _demoGrade(material.grade) == grade &&
            material.chapter == chapter)
        .map((material) => material.id)
        .where((id) => id.isNotEmpty)
        .toList(growable: false);
    repository.createStudyPlan(
      username: student.user.username,
      subject: subject,
      durationDays: duration,
      weakChapters: [chapter],
      guidance:
          'Review the assigned learning resources, practice manually entered questions, and revisit missed answers.',
      resourceIds: resources,
      triggerScore: repository
          .resultsFor(student.user.username)
          .where((result) =>
              canonicalSaamepSubject(result.subject) == subject &&
              result.weakChapters.contains(chapter))
          .firstOrNull
          ?.percentage,
      triggerAssessment: repository
          .resultsFor(student.user.username)
          .where((result) =>
              canonicalSaamepSubject(result.subject) == subject &&
              result.weakChapters.contains(chapter))
          .firstOrNull
          ?.quizTitle,
    );
    _message(
      '${context.tr('Study plan assigned to')} ${student.user.fullName}.',
    );
  }

  Widget _buildPlanner(
    DemoProvider repository,
    List<DemoAccount> students,
  ) {
    final eligibleStudents = students.where((student) =>
        student.user.school == 'MAU Community School' &&
        _demoGrade(student.gradeSection) == 'Grade 8');
    final studentsByUsername = {
      for (final student in eligibleStudents) student.user.username: student,
    };
    final quizzesById = {
      for (final quiz in [...repository.quizzes, ...repository.pastExams])
        quiz.id: quiz,
    };
    final queue = <_DemoPlannerQueueItem>[];
    for (final result in repository.quizResults) {
      if (result.percentage >= 50) continue;
      final student = studentsByUsername[result.username];
      if (student == null) continue;
      final quizId = result.quizId;
      final quiz = quizId == null ? null : quizzesById[quizId];
      final subject = canonicalSaamepSubject(result.subject);
      final gradeLabel =
          _teacherStudentGrade(quiz?.grade ?? student.gradeSection);
      const grade = 8;
      if (_plannerSubjectFilter != 'All Subjects' &&
          subject != _plannerSubjectFilter) {
        continue;
      }
      if (_plannerGradeFilter != 'All' &&
          gradeLabel != _demoGrade(_plannerGradeFilter)) {
        continue;
      }
      final chapter = result.weakChapters.firstOrNull ??
          quiz?.chapter ??
          result.quizTitle ??
          result.assessmentType;
      final plan = repository
          .plansFor(student.user.username)
          .where((item) =>
              item.subject == subject && item.weakChapters.contains(chapter))
          .firstOrNull;
      queue.add(_DemoPlannerQueueItem(
        student: student,
        subject: subject,
        grade: grade,
        chapter: chapter,
        weakTopic:
            '${quiz?.title ?? result.quizTitle ?? result.assessmentType} • $chapter • ${result.percentage}%',
        assessment: quiz?.title ?? result.quizTitle ?? result.assessmentType,
        score: result.percentage,
        completedAt: result.completedAt,
        existingPlan: plan,
      ));
    }
    queue.sort((left, right) => left.score.compareTo(right.score));
    final pendingStudents = queue
        .where((item) => item.existingPlan == null)
        .map((item) => item.student.user.username)
        .toSet()
        .length;
    final activePlans = repository.studyPlans.where((plan) {
      final student = studentsByUsername[plan.username];
      if (student == null) return false;
      final gradeLabel = _teacherStudentGrade(plan.grade);
      return (_plannerSubjectFilter == 'All Subjects' ||
              plan.subject == _plannerSubjectFilter) &&
          (_plannerGradeFilter == 'All' ||
              gradeLabel == _demoGrade(_plannerGradeFilter));
    }).toList()
      ..sort((left, right) => right.createdAt.compareTo(left.createdAt));

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: context.tr('Teacher Planner'),
          subtitle: context
              .tr('Build, send, and track personalized revision roadmaps.'),
          icon: Icons.event_note_outlined,
        ),
        const SizedBox(height: 14),
        Card(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _plannerSummaryCard(
                  context.tr('Pending < 50% students'),
                  '$pendingStudents',
                  const Color(0xFFDC2626),
                ),
                _plannerSummaryCard(
                  context.tr('Active Study Plans'),
                  '${activePlans.length}',
                  const Color(0xFF2468F2),
                ),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<String>(
                    initialValue: _plannerGradeFilter,
                    decoration: InputDecoration(labelText: context.tr('Grade')),
                    items: [
                      DropdownMenuItem(
                          value: 'All', child: Text(context.tr('All'))),
                      DropdownMenuItem(
                          value: 'Grade 8', child: Text(context.tr('Grade 8'))),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _plannerGradeFilter = value);
                      }
                    },
                  ),
                ),
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _plannerSubjectFilter,
                    decoration:
                        InputDecoration(labelText: context.tr('Subject')),
                    items: [
                      DropdownMenuItem(
                        value: 'All Subjects',
                        child: Text(context.tr('All Subjects')),
                      ),
                      ...repository.subjects.map((subject) => DropdownMenuItem(
                          value: subject,
                          child: Text(context.localizedSubject(subject)))),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _plannerSubjectFilter = value);
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        _sectionTitle(
            context, context.tr('A • Students Needing Study Plan (< 50%)')),
        if (queue.isEmpty)
          _EmptyCard(
            message: context.tr(
              'No quiz or past-exam attempts below 50% match these filters.',
            ),
          )
        else
          for (final item in queue) _plannerQueueCard(repository, item),
        const SizedBox(height: 18),
        _sectionTitle(context, context.tr('C • Active & Sent Study Plans')),
        if (activePlans.isEmpty)
          _EmptyCard(message: context.tr('No study plans have been sent yet.'))
        else
          for (final plan in activePlans)
            _plannerPlanCard(repository, plan, studentsByUsername),
      ],
    );
  }

  Widget _plannerSummaryCard(String label, String value, Color color) =>
      SizedBox(
        width: 205,
        child: Card(
          color: const Color(0xFFF8FAFC),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr(label),
                    style: const TextStyle(color: Color(0xFF4B5563))),
                const SizedBox(height: 4),
                Text(value,
                    style: TextStyle(
                      color: color,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    )),
              ],
            ),
          ),
        ),
      );

  Widget _plannerQueueCard(
    DemoProvider repository,
    _DemoPlannerQueueItem item,
  ) =>
      Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 460,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.student.user.fullName,
                      style: const TextStyle(
                        color: Color(0xFF172033),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '${context.localizedSubject(item.subject)} • ${context.tr('Grade')} ${item.grade} • ${context.localizedContent(item.assessment)} • ${context.localizedContent(item.chapter)}',
                      style: const TextStyle(color: Color(0xFF4B5563)),
                    ),
                    Text(
                      '${context.tr('Score below threshold')}: ${item.score}% • ${context.tr(item.existingPlan == null ? 'No matching plan' : 'Plan already sent')}',
                      style: const TextStyle(color: Color(0xFF4B5563)),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFE4E2),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Text(
                  '${item.score}%',
                  style: const TextStyle(
                    color: Color(0xFFB42318),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              FilledButton.icon(
                onPressed: () => _openPlannerBuilder(
                  repository,
                  item,
                  existingPlan: item.existingPlan,
                ),
                icon: Icon(item.existingPlan == null
                    ? Icons.add_task
                    : Icons.edit_outlined),
                label: Text(item.existingPlan == null
                    ? context.tr('Create 3/7-Day Plan')
                    : context.tr('View / Edit Plan')),
              ),
            ],
          ),
        ),
      );

  Widget _plannerPlanCard(
    DemoProvider repository,
    DemoStudyPlan plan,
    Map<String, DemoAccount> studentsByUsername,
  ) {
    final student = studentsByUsername[plan.username];
    final attachedCount =
        plan.resourceIds.length + plan.videoIds.length + plan.quizIds.length;
    return Card(
      color: Colors.white,
      child: ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFEAF1FF),
          child: Icon(Icons.event_note_outlined, color: Color(0xFF2468F2)),
        ),
        title: Text(
          '${student?.user.fullName ?? plan.username} • ${context.localizedContent(plan.title ?? context.localizedSubject(plan.subject), plan.titleAm)}',
          style: const TextStyle(
            color: Color(0xFF172033),
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          '${context.tr('Grade')} ${AppConstants.gradeLevel(plan.grade)} • '
          '${plan.weakTopic != null ? context.localizedContent(plan.weakTopic!, plan.weakTopicAm) : plan.weakChapters.asMap().entries.map((entry) => context.localizedContent(entry.value, plan.weakChaptersAm.length > entry.key ? plan.weakChaptersAm[entry.key] : null)).join(', ')} • '
          '${plan.durationDays}-${context.tr('Day')} • $attachedCount ${context.tr('resources')} • ${plan.completedDayCount} / ${plan.durationDays} ${context.tr('days')} ${context.tr('completed')}',
          style: const TextStyle(color: Color(0xFF4B5563)),
        ),
        trailing: Wrap(
          spacing: 2,
          children: [
            IconButton(
              tooltip: context.tr('View study plan'),
              icon: const Icon(Icons.visibility_outlined),
              onPressed: () => _viewStudyPlan(plan),
            ),
            IconButton(
              tooltip: context.tr('Edit study plan'),
              icon: const Icon(Icons.edit_outlined, color: Color(0xFF2468F2)),
              onPressed: student == null
                  ? null
                  : () => _openPlannerBuilder(
                        repository,
                        _queueItemForPlan(repository, student, plan),
                        existingPlan: plan,
                      ),
            ),
            IconButton(
              tooltip: context.tr('Delete study plan'),
              icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
              onPressed: () => _confirmDelete(
                context.tr('Delete this study plan?'),
                () => repository.deleteStudyPlan(plan.id),
              ),
            ),
          ],
        ),
      ),
    );
  }

  _DemoPlannerQueueItem _queueItemForPlan(
    DemoProvider repository,
    DemoAccount student,
    DemoStudyPlan plan,
  ) {
    final result = repository
        .resultsFor(student.user.username)
        .where((item) => canonicalSaamepSubject(item.subject) == plan.subject)
        .toList()
      ..sort((left, right) => right.completedAt.compareTo(left.completedAt));
    final latest = result.firstOrNull;
    return _DemoPlannerQueueItem(
      student: student,
      subject: plan.subject,
      grade: AppConstants.gradeLevel(plan.grade),
      chapter: plan.weakChapters.firstOrNull ?? 'Review',
      weakTopic: plan.weakTopic ??
          '${plan.weakChapters.join(', ')} • ${latest?.percentage ?? 0}%',
      assessment: latest?.quizTitle ?? latest?.assessmentType ?? 'Study Plan',
      score: latest?.percentage ?? 0,
      completedAt: latest?.completedAt ?? plan.createdAt,
      existingPlan: plan,
    );
  }

  Future<void> _viewStudyPlan(DemoStudyPlan plan) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.tr('Study Plan roadmap')),
          content: SizedBox(
            width: 540,
            child: SingleChildScrollView(
              child: _StudyPlanCard(plan: plan, readOnly: true),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.tr('Close')),
            ),
          ],
        ),
      );

  Future<void> _openPlannerBuilder(
    DemoProvider repository,
    _DemoPlannerQueueItem item, {
    DemoStudyPlan? existingPlan,
  }) async {
    final gradeLabel = 'Grade ${item.grade}';
    final gradeKey = _demoGrade(gradeLabel);
    final books = repository.materials
        .where((material) =>
            canonicalSaamepSubject(material.subject) == item.subject &&
            _demoGrade(material.grade) == gradeKey &&
            !_isDemoVideoKind(material))
        .toList(growable: false);
    final videos = repository.materials
        .where((material) =>
            canonicalSaamepSubject(material.subject) == item.subject &&
            _demoGrade(material.grade) == gradeKey &&
            _isDemoVideoKind(material))
        .toList(growable: false);
    final quizzes = repository.quizzes
        .where((quiz) =>
            canonicalSaamepSubject(quiz.subject) == item.subject &&
            _demoGrade(quiz.grade) == gradeKey &&
            quiz.isPublished)
        .toList(growable: false);
    final topic = TextEditingController(text: item.weakTopic);
    final guidance = TextEditingController(
      text: existingPlan?.guidance ??
          'Review the assigned resources, practice the target topic, and explain missed answers.',
    );
    var duration = existingPlan?.durationDays ?? 3;
    var dailyFocus = List<String>.generate(
      duration,
      (index) {
        final stored = existingPlan?.dailyFocus;
        if (stored != null &&
            index < stored.length &&
            stored[index].isNotEmpty) {
          return stored[index];
        }
        return 'Revise ${item.chapter}, study the selected resources, and complete practice questions.';
      },
    );
    final selectedBooks = <String>{
      ...?existingPlan?.resourceIds,
    };
    final selectedVideos = <String>{
      ...?existingPlan?.videoIds,
    };
    final selectedQuizzes = <String>{
      ...?existingPlan?.quizIds,
    };
    final draft = await showDialog<_DemoStudyPlanDraft>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(existingPlan == null
              ? context.tr('Adaptive Study Plan Builder')
              : context.tr('Edit Study Plan')),
          content: SizedBox(
            width: 640,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 620),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item.student.user.fullName} • ${context.tr(gradeLabel)} • ${context.localizedSubject(item.subject)}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<int>(
                      initialValue: duration,
                      decoration: InputDecoration(
                        labelText: context.tr('Plan duration'),
                      ),
                      items: [
                        DropdownMenuItem(
                            value: 3, child: Text(context.tr('3 Days'))),
                        DropdownMenuItem(
                            value: 7, child: Text(context.tr('7 Days'))),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() {
                          final previous = dailyFocus;
                          duration = value;
                          dailyFocus = List.generate(
                            duration,
                            (index) => index < previous.length
                                ? previous[index]
                                : 'Revise ${item.chapter}, study the selected resources, and complete practice questions.',
                          );
                        });
                      },
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: topic,
                      decoration: InputDecoration(
                        labelText: context.tr('Weak topic and score'),
                      ),
                      minLines: 1,
                      maxLines: 2,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      context.tr('Day-by-day roadmap'),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    for (var index = 0; index < duration; index++)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: TextFormField(
                          key: ValueKey(
                              'planner-focus-${item.student.user.username}-$index'),
                          initialValue: dailyFocus[index],
                          decoration: InputDecoration(
                            labelText:
                                '${context.tr('Day')} ${index + 1} ${context.tr('revision focus')}',
                          ),
                          onChanged: (value) => dailyFocus[index] = value,
                        ),
                      ),
                    const SizedBox(height: 12),
                    Text(
                      context.tr('Suggested Books (PDF / Word)'),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (books.isEmpty)
                      Text(context
                          .tr('No matching uploaded books are available.'))
                    else
                      for (final book in books)
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: selectedBooks.contains(book.id),
                          title: Text(context.localizedContent(
                              book.title, book.titleAm)),
                          subtitle: Text(
                              '${context.localizedContent(book.chapter, book.chapterAm)} • ${context.tr(book.kind)}'),
                          onChanged: (selected) => setDialogState(() {
                            if (selected == true) {
                              selectedBooks.add(book.id);
                            } else {
                              selectedBooks.remove(book.id);
                            }
                          }),
                        ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr('Suggested YouTube Video Lessons'),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (videos.isEmpty)
                      Text(context
                          .tr('No matching video lessons are available.'))
                    else
                      for (final video in videos)
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: selectedVideos.contains(video.id),
                          title: Text(context.localizedContent(
                              video.title, video.titleAm)),
                          subtitle: Text(context.localizedContent(
                              video.chapter, video.chapterAm)),
                          onChanged: (selected) => setDialogState(() {
                            if (selected == true) {
                              selectedVideos.add(video.id);
                            } else {
                              selectedVideos.remove(video.id);
                            }
                          }),
                        ),
                    const SizedBox(height: 8),
                    Text(
                      context.tr('Practice Quizzes'),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (quizzes.isEmpty)
                      Text(context.tr(
                        'No matching published practice quizzes are available.',
                      ))
                    else
                      for (final quiz in quizzes)
                        CheckboxListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          value: selectedQuizzes.contains(quiz.id),
                          title: Text(context.localizedContent(
                              quiz.title, quiz.titleAm)),
                          subtitle: Text(context.localizedContent(
                              quiz.chapter, quiz.chapterAm)),
                          onChanged: (selected) => setDialogState(() {
                            if (selected == true) {
                              selectedQuizzes.add(quiz.id);
                            } else {
                              selectedQuizzes.remove(quiz.id);
                            }
                          }),
                        ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: guidance,
                      decoration: InputDecoration(
                        labelText: context.tr('Teacher guidance'),
                      ),
                      minLines: 2,
                      maxLines: 3,
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton.icon(
              onPressed: () {
                if (topic.text.trim().isEmpty ||
                    dailyFocus.any((focus) => focus.trim().isEmpty)) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    SnackBar(
                      content: Text(context.tr(
                        'Please complete the weak topic and each day focus.',
                      )),
                    ),
                  );
                  return;
                }
                Navigator.pop(
                  dialogContext,
                  _DemoStudyPlanDraft(
                    durationDays: duration,
                    weakTopic: topic.text.trim(),
                    guidance: guidance.text.trim(),
                    dailyFocus: List.unmodifiable(dailyFocus),
                    bookIds: List.unmodifiable(selectedBooks),
                    videoIds: List.unmodifiable(selectedVideos),
                    quizIds: List.unmodifiable(selectedQuizzes),
                  ),
                );
              },
              icon: const Icon(Icons.send_outlined),
              label: Text(context.tr('Send Study Plan')),
            ),
          ],
        ),
      ),
    );
    topic.dispose();
    guidance.dispose();
    if (draft == null || !mounted) return;
    final chapters = existingPlan?.weakChapters ?? [item.chapter];
    if (existingPlan == null) {
      repository.createStudyPlan(
        username: item.student.user.username,
        subject: item.subject,
        durationDays: draft.durationDays,
        weakChapters: chapters,
        guidance: draft.guidance,
        resourceIds: draft.bookIds,
        grade: gradeLabel,
        weakTopic: draft.weakTopic,
        dailyFocus: draft.dailyFocus,
        videoIds: draft.videoIds,
        quizIds: draft.quizIds,
        triggerScore: item.score,
        triggerAssessment: item.assessment,
      );
    } else {
      repository.updateStudyPlan(
        id: existingPlan.id,
        durationDays: draft.durationDays,
        guidance: draft.guidance,
        weakChapters: chapters,
        weakTopic: draft.weakTopic,
        dailyFocus: draft.dailyFocus,
        resourceIds: draft.bookIds,
        videoIds: draft.videoIds,
        quizIds: draft.quizIds,
      );
    }
    _message(
        '${context.tr('Study plan sent to')} ${item.student.user.fullName}.');
  }

  Widget _buildProfile(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    if (user == null) {
      return Center(child: Text(context.tr('Teacher profile is unavailable.')));
    }
    final repository = context.watch<DemoProvider?>();
    if (repository == null) {
      return Center(child: Text(context.tr('Teacher data is unavailable.')));
    }
    final appearance = context.watch<AppearanceProvider>();
    final teacherMaterials = repository.materials;
    final quizCount = repository.quizzes
        .where((quiz) => quiz.createdBy == user.username)
        .length;
    final pastExamCount = repository.pastExams
        .where((quiz) => quiz.createdBy == user.username)
        .length;
    final bookCount = teacherMaterials
        .where((material) => const {
              'Textbook',
              'Reference Book',
              'PDF Notes',
            }.contains(material.kind))
        .length;
    final videoCount =
        teacherMaterials.where((material) => _isDemoVideoKind(material)).length;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: const Color(0xFFEAF1FF),
                  foregroundColor: const Color(0xFF1D4ED8),
                  child: Text(
                    user.fullName
                        .split(RegExp(r'\s+'))
                        .where((part) => part.isNotEmpty)
                        .take(2)
                        .map((part) => part[0].toUpperCase())
                        .join(),
                    style: const TextStyle(
                        fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 16),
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
                          Chip(label: Text(context.tr('Role: Teacher'))),
                          Chip(label: Text(context.tr('Status: Active'))),
                          Chip(label: Text(context.tr('Grade 8'))),
                          Chip(
                            label: Text(
                              '${context.tr('Specialization')}: ${context.localizedSubject(user.specialization ?? 'Not set')}',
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
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _sectionTitle(context, context.tr('Teaching contribution')),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _profileCount(
                        context.tr('Books'), bookCount, Icons.menu_book),
                    _profileCount(
                        context.tr('Quizzes'), quizCount, Icons.quiz_outlined),
                    _profileCount(context.tr('Past Exams'), pastExamCount,
                        Icons.history_edu),
                    _profileCount(
                        context.tr('Videos'), videoCount, Icons.play_circle),
                    _profileCount(
                      context.tr('Study Plans'),
                      repository.studyPlans.length,
                      Icons.event_note,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.edit_outlined),
            title: Text(context.tr('Edit profile')),
            subtitle:
                Text(context.tr('Update your full name and specialization.')),
            trailing: const Icon(Icons.chevron_right),
            onTap: _editTeacherProfile,
          ),
        ),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: Text(context.tr('Dark Mode (Night Mode)')),
                value: appearance.darkMode,
                onChanged: (value) =>
                    unawaited(_setAppearance(darkMode: value)),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.contrast_outlined),
                title: Text(context.tr('High-Contrast Mode')),
                value: appearance.highContrast,
                onChanged: (value) =>
                    unawaited(_setAppearance(highContrast: value)),
              ),
            ],
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _sectionTitle(context, context.tr('Account security')),
                Text(
                  context.tr(
                      'Your saved recovery answer is never displayed. Keep your sign-in credentials private.'),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _updateTeacherSecurityQuestion,
                  icon: const Icon(Icons.security_outlined),
                  label: Text(context.tr('Set or update security question')),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _updateTeacherPassword,
                  icon: const Icon(Icons.lock_reset),
                  label: Text(context.tr(user.mustChangePassword
                      ? 'Set permanent password'
                      : 'Change password')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        FilledButton.icon(
          onPressed: () => unawaited(_confirmTeacherLogout(context)),
          icon: const Icon(Icons.logout),
          label: Text(context.tr('Logout')),
          style:
              FilledButton.styleFrom(backgroundColor: const Color(0xFFB42318)),
        ),
      ],
    );
  }

  Widget _profileCount(String label, int count, IconData icon) => Chip(
        avatar: Icon(icon, size: 18),
        label: Text('${context.tr(label)}: $count'),
      );

  Future<void> _editTeacherProfile() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    final fullName = TextEditingController(text: user.fullName);
    var specialization = user.specialization ?? _selectedSubject;
    final formKey = GlobalKey<FormState>();
    try {
      final submitted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(context.tr('Edit teacher profile')),
            content: Form(
              key: formKey,
              child: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: fullName,
                      maxLength: 120,
                      decoration:
                          InputDecoration(labelText: context.tr('Full name')),
                      validator: (value) =>
                          value == null || value.trim().isEmpty
                              ? context.tr('Full name is required.')
                              : null,
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: specialization,
                      isExpanded: true,
                      decoration: InputDecoration(
                          labelText: context.tr('Specialization')),
                      items: saamepGrade8Subjects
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
                child: Text(context.tr('Cancel')),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: Text(context.tr('Save profile')),
              ),
            ],
          ),
        ),
      );
      if (submitted != true || !mounted) return;
      final auth = context.read<AuthProvider>();
      final saved = await auth.updateTeacherProfile(
        fullName: fullName.text,
        specialization: specialization,
      );
      if (mounted) {
        _message(saved
            ? context.tr('Profile updated.')
            : auth.errorMessage ?? 'Profile update failed.');
      }
    } finally {
      fullName.dispose();
    }
  }

  Future<void> _updateTeacherSecurityQuestion() async {
    final answer = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var question = AuthProvider.securityQuestions.first;
    try {
      final submitted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(context.tr('Set security question')),
            content: SizedBox(
              width: 440,
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      initialValue: question,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: context.tr('Recovery question'),
                      ),
                      items: AuthProvider.securityQuestions
                          .map((item) => DropdownMenuItem(
                                value: item,
                                child: Text(context.tr(item)),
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
                      decoration: InputDecoration(
                        labelText: context.tr('Recovery answer'),
                      ),
                      validator: (value) =>
                          value == null || value.trim().length < 2
                              ? context.tr('Enter a recovery answer.')
                              : null,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(context.tr('Cancel')),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: Text(context.tr('Save recovery question')),
              ),
            ],
          ),
        ),
      );
      if (submitted != true || !mounted) return;
      final auth = context.read<AuthProvider>();
      final saved = await auth.updateTeacherSecurityQuestion(
        securityQuestion: question,
        securityAnswer: answer.text,
      );
      if (mounted) {
        _message(saved
            ? 'Recovery question updated.'
            : auth.errorMessage ?? 'Recovery update failed.');
      }
    } finally {
      answer.dispose();
    }
  }

  Future<void> _updateTeacherPassword() async {
    final auth = context.read<AuthProvider>();
    final user = auth.user;
    if (user == null) return;
    final currentPassword = TextEditingController();
    final password = TextEditingController();
    final confirmation = TextEditingController();
    final answer = TextEditingController();
    final formKey = GlobalKey<FormState>();
    var question = AuthProvider.securityQuestions.first;
    try {
      final saved = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(context.tr(user.mustChangePassword
                ? 'Set permanent credentials'
                : 'Change password')),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!user.mustChangePassword)
                        TextFormField(
                          controller: currentPassword,
                          obscureText: true,
                          decoration: InputDecoration(
                            labelText: context.tr('Current password'),
                          ),
                          validator: (value) => value == null || value.isEmpty
                              ? context.tr('Enter your current password.')
                              : null,
                        ),
                      TextFormField(
                        controller: password,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: context.tr('New password'),
                          helperText: context.tr('Use at least 12 characters.'),
                        ),
                        validator: (value) => value == null || value.length < 12
                            ? context
                                .tr('Password must be at least 12 characters.')
                            : null,
                      ),
                      TextFormField(
                        controller: confirmation,
                        obscureText: true,
                        decoration: InputDecoration(
                          labelText: context.tr('Confirm password'),
                        ),
                        validator: (value) => value != password.text
                            ? context.tr('Passwords do not match.')
                            : null,
                      ),
                      if (user.mustChangePassword) ...[
                        DropdownButtonFormField<String>(
                          initialValue: question,
                          isExpanded: true,
                          decoration: InputDecoration(
                            labelText: context.tr('Recovery question'),
                          ),
                          items: AuthProvider.securityQuestions
                              .map((item) => DropdownMenuItem(
                                    value: item,
                                    child: Text(context.tr(item)),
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
                          decoration: InputDecoration(
                            labelText: context.tr('Recovery answer'),
                          ),
                          validator: (value) =>
                              value == null || value.trim().length < 2
                                  ? context.tr('Enter a recovery answer.')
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
                child: Text(context.tr('Cancel')),
              ),
              FilledButton(
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: Text(context.tr('Save password')),
              ),
            ],
          ),
        ),
      );
      if (saved != true || !mounted) return;
      final bool changed;
      if (user.mustChangePassword) {
        changed = await auth.completeCredentialSetup(
          newPassword: password.text,
          confirmPassword: confirmation.text,
          securityQuestion: question,
          securityAnswer: answer.text,
        );
      } else {
        changed = await auth.changeTeacherPassword(
          currentPassword: currentPassword.text,
          newPassword: password.text,
        );
      }
      if (mounted) {
        _message(changed
            ? context.tr('Password updated.')
            : auth.errorMessage ?? 'Password update failed.');
      }
    } finally {
      currentPassword.dispose();
      password.dispose();
      confirmation.dispose();
      answer.dispose();
    }
  }

  Future<void> _setAppearance({bool? darkMode, bool? highContrast}) async {
    final appearance = context.read<AppearanceProvider>();
    try {
      if (darkMode != null) await appearance.setDarkMode(darkMode);
      if (highContrast != null) {
        await appearance.setHighContrast(highContrast);
      }
    } on Object {
      if (mounted)
        _message(context.tr('Appearance preferences could not be saved.'));
    }
  }

  Future<void> _confirmTeacherLogout(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Log out?')),
        content: Text(
          context.tr(
              'This will end your session and clear the active account from this device.'),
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
    if (confirmed == true && context.mounted) {
      await _switchDemoActor(context);
    }
  }

  Widget _performanceCard(DemoProvider repository, DemoAccount student) {
    final results = repository.resultsFor(student.user.username);
    final average = _studentAverage(repository, student);
    final status = average == null
        ? 'No attempts'
        : average < 50
            ? 'At-Risk'
            : average < 80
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
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _showStudentDetail(repository, student),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 25,
                backgroundColor: const Color(0xFFEAF1FF),
                foregroundColor: const Color(0xFF1D4ED8),
                child: Text(
                  student.user.fullName
                      .split(RegExp(r'\s+'))
                      .where((part) => part.isNotEmpty)
                      .take(2)
                      .map((part) => part[0].toUpperCase())
                      .join(),
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      student.user.fullName,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '@${student.user.username} • ID ${student.user.id}',
                      style: const TextStyle(color: Color(0xFF374151)),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _studentMetadataChip(
                          context.tr(student.user.school.isEmpty
                              ? 'MAU Community School'
                              : student.user.school),
                          Icons.location_city_outlined,
                        ),
                        _studentMetadataChip(
                          '${context.tr(student.gradeSection ?? 'Grade not set')}'
                          '${_sectionFor(student) == null ? '' : ' • ${context.tr('Section')} ${_sectionFor(student)}'}',
                          Icons.school_outlined,
                        ),
                        _studentMetadataChip(
                          context.tr('Gender: Not provided'),
                          Icons.person_outline,
                        ),
                        _studentMetadataChip(
                          '${results.length} ${context.tr('attempts')}',
                          Icons.fact_check_outlined,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: statusColor),
                    ),
                    child: Text(
                      context.tr(status),
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    average == null ? '—' : '${average.toStringAsFixed(1)}%',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _studentMetadataChip(String label, IconData icon) => Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(icon, size: 15, color: const Color(0xFF374151)),
        label: Text(label, style: const TextStyle(color: Color(0xFF111827))),
        backgroundColor: const Color(0xFFF3F4F6),
        side: const BorderSide(color: Color(0xFFD1D5DB)),
      );

  Future<void> _showStudentDetail(
    DemoProvider repository,
    DemoAccount student,
  ) async {
    final attempts = repository.resultsFor(student.user.username).toList()
      ..sort((left, right) => right.completedAt.compareTo(left.completedAt));
    final quizzesById = {
      for (final quiz in [...repository.quizzes, ...repository.pastExams])
        quiz.id: quiz,
    };
    final resultsBySubject = <String, List<DemoQuizResult>>{};
    final weakChaptersBySubject = <String, Set<String>>{};
    final chapterScores = <String, List<int>>{};
    for (final attempt in attempts) {
      resultsBySubject.putIfAbsent(attempt.subject, () => []).add(attempt);
      final quiz = attempt.quizId == null ? null : quizzesById[attempt.quizId];
      final chapters = attempt.weakChapters.isNotEmpty
          ? attempt.weakChapters
          : [if (quiz != null) quiz.chapter];
      final chapter =
          quiz?.chapter ?? chapters.firstOrNull ?? 'Chapter not recorded';
      chapterScores.putIfAbsent('${attempt.subject}|$chapter', () => [])
        ..add(attempt.percentage);
      if (attempt.percentage < 50) {
        weakChaptersBySubject
            .putIfAbsent(attempt.subject, () => <String>{})
            .addAll(chapters.where((chapter) => chapter.trim().isNotEmpty));
      }
    }
    final plans = repository.plansFor(student.user.username);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) => SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * 0.9,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
            child: Column(
              children: [
                Container(
                  width: 42,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF9CA3AF),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        sheetContext.tr('Student academic performance'),
                        style: Theme.of(sheetContext).textTheme.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: sheetContext.tr('Close student details'),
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
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(student.user.fullName,
                                  style: Theme.of(sheetContext)
                                      .textTheme
                                      .titleMedium),
                              const SizedBox(height: 5),
                              Text(
                                  '@${student.user.username} • ID ${student.user.id}'),
                              Text(
                                '${sheetContext.tr(student.gradeSection ?? 'Grade not set')} • '
                                '${sheetContext.tr(student.user.school.isEmpty ? 'MAU Community School' : student.user.school)}',
                              ),
                              Text(sheetContext.tr('Gender: Not provided')),
                              Text(
                                '${sheetContext.tr('Overall average')}: ${_studentAverage(repository, student)?.toStringAsFixed(1) ?? sheetContext.tr('No attempts')}'
                                '${_studentAverage(repository, student) == null ? '' : '%'} • ${attempts.length} ${sheetContext.tr('attempts')}',
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        sheetContext.tr('Subject and chapter performance'),
                        style: Theme.of(sheetContext).textTheme.titleMedium,
                      ),
                      if (resultsBySubject.isEmpty)
                        _EmptyCard(
                          message: sheetContext.tr(
                            'No quiz or past-exam attempts have been recorded.',
                          ),
                        )
                      else
                        for (final subjectEntry
                            in resultsBySubject.entries) ...[
                          Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                      sheetContext
                                          .localizedSubject(subjectEntry.key),
                                      style: Theme.of(sheetContext)
                                          .textTheme
                                          .titleMedium),
                                  Text(
                                    '${sheetContext.tr('Average')}: ${(subjectEntry.value.fold<int>(0, (sum, result) => sum + result.percentage) / subjectEntry.value.length).toStringAsFixed(1)}% • ${subjectEntry.value.length} ${sheetContext.tr('attempts')}',
                                  ),
                                  const Divider(),
                                  for (final chapterEntry in chapterScores
                                      .entries
                                      .where((entry) => entry.key
                                          .startsWith('${subjectEntry.key}|')))
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 3),
                                      child: Text(
                                        '${sheetContext.localizedContent(chapterEntry.key.split('|').last)}: '
                                        '${(chapterEntry.value.fold<int>(0, (sum, score) => sum + score) / chapterEntry.value.length).toStringAsFixed(1)}%'
                                        '${(weakChaptersBySubject[subjectEntry.key] ?? {}).contains(chapterEntry.key.split('|').last) ? ' • ${sheetContext.tr('Weak chapter')}' : ''}',
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      const SizedBox(height: 8),
                      Text(
                        sheetContext.tr('Recent quizzes and past exams'),
                        style: Theme.of(sheetContext).textTheme.titleMedium,
                      ),
                      if (attempts.isEmpty)
                        _EmptyCard(
                            message:
                                sheetContext.tr('No assessment attempts yet.'))
                      else
                        for (final attempt in attempts.take(10))
                          Card(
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
                                '${_localizedDemoResultTitle(sheetContext, repository, attempt)} • ${attempt.percentage}%',
                              ),
                              subtitle: Text(
                                '${sheetContext.tr(attempt.assessmentType)} • ${attempt.score}/${attempt.total} • ${_shortDate(attempt.completedAt)}'
                                '${attempt.weakChapters.isEmpty ? '' : ' • ${sheetContext.tr('Weak')}: ${attempt.weakChapters.map(sheetContext.localizedContent).join(', ')}'}',
                              ),
                            ),
                          ),
                      const SizedBox(height: 8),
                      Text(
                        sheetContext.tr('Assigned study plans'),
                        style: Theme.of(sheetContext).textTheme.titleMedium,
                      ),
                      if (plans.isEmpty)
                        _EmptyCard(
                            message: sheetContext
                                .tr('No active study plans assigned.'))
                      else
                        for (final plan in plans.reversed)
                          _StudyPlanCard(plan: plan, readOnly: true),
                      if (weakChaptersBySubject.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        FilledButton.icon(
                          onPressed: () => _createStudentStudyPlan(
                            sheetContext,
                            repository,
                            student,
                            weakChaptersBySubject,
                          ),
                          icon: const Icon(
                              Icons.playlist_add_check_circle_outlined),
                          label: Text(sheetContext
                              .tr('Create / Send Study Plan (UC-06)')),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createStudentStudyPlan(
    BuildContext sheetContext,
    DemoProvider repository,
    DemoAccount student,
    Map<String, Set<String>> weakChaptersBySubject,
  ) async {
    var selectedSubject = weakChaptersBySubject.keys.first;
    var durationDays = 3;
    final request = await showDialog<_TeacherStudyPlanRequest>(
      context: sheetContext,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(dialogContext.tr('Create personalized study plan')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: selectedSubject,
                decoration: InputDecoration(
                    labelText: dialogContext.tr('Weak subject')),
                items: weakChaptersBySubject.keys
                    .map((subject) => DropdownMenuItem(
                          value: subject,
                          child: Text(dialogContext.localizedSubject(subject)),
                        ))
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => selectedSubject = value);
                  }
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<int>(
                initialValue: durationDays,
                decoration: InputDecoration(
                    labelText: dialogContext.tr('Plan duration')),
                items: [
                  DropdownMenuItem(
                      value: 3, child: Text(dialogContext.tr('3 days'))),
                  DropdownMenuItem(
                      value: 7, child: Text(dialogContext.tr('7 days'))),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setDialogState(() => durationDays = value);
                  }
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(dialogContext.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                _TeacherStudyPlanRequest(selectedSubject, durationDays),
              ),
              child: Text(dialogContext.tr('Send plan')),
            ),
          ],
        ),
      ),
    );
    if (request == null || !sheetContext.mounted) return;
    final weakChapters = weakChaptersBySubject[request.subject]!.toList();
    final grade = _demoGrade(student.gradeSection);
    final resources = repository.materials
        .where((material) =>
            canonicalSaamepSubject(material.subject) == request.subject &&
            _demoGrade(material.grade) == grade &&
            weakChapters.contains(material.chapter) &&
            material.id.isNotEmpty)
        .map((material) => material.id)
        .toList();
    repository.createStudyPlan(
      username: student.user.username,
      subject: request.subject,
      durationDays: request.durationDays,
      weakChapters: weakChapters,
      guidance:
          'Review assigned learning resources, practice manually entered questions, and revisit missed answers.',
      resourceIds: resources,
    );
    Navigator.pop(sheetContext);
    _message(
        '${context.tr('Study plan assigned to')} ${student.user.fullName}.');
  }

  Widget _trendCard(DemoProvider repository, DemoAccount student) {
    final attempts = repository
        .resultsFor(student.user.username)
        .where((result) => result.subject == _selectedSubject)
        .toList()
      ..sort((left, right) => left.completedAt.compareTo(right.completedAt));
    final recent =
        attempts.length > 6 ? attempts.sublist(attempts.length - 6) : attempts;
    final latest = recent.last;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(student.user.fullName)),
                Text(
                  '${latest.percentage}%',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 48,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final result in recent)
                    Expanded(
                      child: Tooltip(
                        message:
                            '${result.percentage}% • ${_shortDate(result.completedAt)}',
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 3),
                          child: Container(
                            height: (result.percentage * 0.42)
                                .clamp(4.0, 40.0)
                                .toDouble(),
                            decoration: BoxDecoration(
                              color:
                                  result.percentage < repository.atRiskThreshold
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFF16A36A),
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '@${student.user.username} • last ${recent.length} attempts',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  DemoQuizResult? _latestResult(DemoProvider repository, String username) {
    return _latestResultFor(
      repository,
      username,
      subject: _selectedSubject,
    );
  }

  DemoQuizResult? _latestResultFor(
    DemoProvider repository,
    String username, {
    required String subject,
  }) {
    DemoQuizResult? latest;
    for (final result in repository
        .resultsFor(username)
        .where((item) => item.subject == subject)) {
      if (latest == null || result.completedAt.isAfter(latest.completedAt)) {
        latest = result;
      }
    }
    return latest;
  }

  bool _isAtRisk(
    DemoProvider repository,
    String username, {
    String? subject,
  }) {
    final result = _latestResultFor(
      repository,
      username,
      subject: subject ?? _selectedSubject,
    );
    return result != null && result.percentage < repository.atRiskThreshold;
  }

  Set<String> _planChapterSet(
    DemoAccount? student,
    DemoProvider repository,
  ) {
    final entered = _planChapters.text
        .split(',')
        .map((chapter) => chapter.trim())
        .where((chapter) => chapter.isNotEmpty)
        .toSet();
    if (entered.isNotEmpty) return entered;
    final username = student?.user.username;
    if (username == null) return const {};
    return _latestResultFor(repository, username, subject: _planSubject)
            ?.weakChapters
            .toSet() ??
        const {};
  }

  String _shortDate(DateTime date) => '${date.month}/${date.day}/${date.year}';

  Widget _sectionTitle(BuildContext context, String title) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(title, style: Theme.of(context).textTheme.titleLarge),
      );

  void _saveMaterial(DemoProvider repository) {
    if (_title.text.trim().isEmpty ||
        _grade.text.trim().isEmpty ||
        _chapter.text.trim().isEmpty) {
      _message(context.tr('Complete the subject, grade, chapter, and title.'));
      return;
    }
    if (_materialKind == 'Video URL' &&
        !_isValidYouTubeUrl(_content.text.trim())) {
      _message(context.tr('Invalid URL Format'));
      return;
    }
    final durationText = _videoDuration.text.trim();
    final durationSeconds =
        durationText.isEmpty ? null : int.tryParse(durationText);
    if (_materialKind == 'Video URL' &&
        durationText.isNotEmpty &&
        (durationSeconds == null || durationSeconds < 1)) {
      _message(context.tr('Duration must be a positive number of seconds.'));
      return;
    }
    if (_materialKind == 'Material' && _content.text.trim().isEmpty) {
      _message(context.tr('Enter the study material content.'));
      return;
    }
    final existingMaterials = _editingMaterialId == null
        ? const <DemoMaterial>[]
        : repository.materials
            .where((item) => item.id == _editingMaterialId)
            .toList();
    final existing = existingMaterials.isEmpty ? null : existingMaterials.first;
    final titleAm = _titleAm.text.trim();
    final chapterAm = _chapterAm.text.trim();
    final contentAm = _contentAm.text.trim();
    final descriptionAm = _videoDescriptionAm.text.trim();
    final material = DemoMaterial(
      id: _editingMaterialId ?? '',
      subject: _materialSubject,
      grade: _grade.text.trim(),
      chapter: _chapter.text.trim(),
      title: _title.text.trim(),
      kind: _materialKind,
      content: _materialKind == 'Video URL' || _materialKind == 'Material'
          ? _content.text.trim()
          : '',
      description: _materialKind == 'Video URL'
          ? _videoDescription.text.trim()
          : existing?.description,
      durationSeconds: _materialKind == 'Video URL'
          ? durationSeconds
          : existing?.durationSeconds,
      thumbnailUrl: _materialKind == 'Video URL'
          ? youtubeThumbnailUrl(_content.text.trim())
          : existing?.thumbnailUrl,
      titleAm: titleAm.isEmpty ? null : titleAm,
      chapterAm: chapterAm.isEmpty ? null : chapterAm,
      contentAm: contentAm.isEmpty ? null : contentAm,
      descriptionAm: descriptionAm.isEmpty ? null : descriptionAm,
    );
    if (_editingMaterialId == null) {
      repository.addMaterial(material);
    } else {
      repository.updateMaterial(material);
    }
    _cancelMaterialEdit();
    _message(context.tr('Study material saved.'));
  }

  void _saveQuestion(DemoProvider repository, String assessmentType) {
    if (_prompt.text.trim().isEmpty ||
        _grade.text.trim().isEmpty ||
        _chapter.text.trim().isEmpty ||
        _options.any((option) => option.text.trim().isEmpty) ||
        _explanation.text.trim().isEmpty) {
      _message(context.tr(
          'Complete the question, chapter, four options, and explanation.'));
      return;
    }
    final optionsAm = _optionsAm.map((option) => option.text.trim()).toList();
    final question = DemoQuestion(
      id: _editingQuestionId ?? '',
      subject: _questionSubject,
      grade: _grade.text.trim(),
      chapter: _chapter.text.trim(),
      prompt: _prompt.text.trim(),
      options: _options.map((option) => option.text.trim()).toList(),
      correctIndex: _correctAnswer,
      explanation: _explanation.text.trim(),
      assessmentType: assessmentType,
      chapterAm: _chapterAm.text.trim().isEmpty ? null : _chapterAm.text.trim(),
      promptAm: _promptAm.text.trim().isEmpty ? null : _promptAm.text.trim(),
      optionsAm:
          optionsAm.any((option) => option.isNotEmpty) ? optionsAm : null,
      explanationAm: _explanationAm.text.trim().isEmpty
          ? null
          : _explanationAm.text.trim(),
    );
    if (_editingQuestionId == null) {
      repository.addQuestion(question);
    } else {
      repository.updateQuestion(question);
    }
    _cancelQuestionEdit();
    _message(context.tr('Question saved to the question bank.'));
  }

  void _saveManagedQuiz(
    DemoProvider repository,
    BuildContext dialogContext,
  ) {
    final title = _quizTitle.text.trim();
    final chapter = _quizChapter.text.trim();
    if (title.isEmpty ||
        chapter.isEmpty ||
        !const [7, 8].contains(_quizGrade) ||
        (_editingQuizType == 'PAST_EXAM' &&
            (_quizGrade != 8 ||
                !saamepPastExamYears.contains(_quizExamYear))) ||
        _quizDuration < 1 ||
        _quizDuration > 180) {
      _message(context.tr('Please fill all required fields'));
      return;
    }
    final visibleExisting = _editingQuizId == null
        ? const <DemoQuiz>[]
        : (_editingQuizType == 'PAST_EXAM'
                ? repository.pastExams
                : repository.quizzes)
            .where((quiz) => quiz.id == _editingQuizId)
            .toList();
    final existing = visibleExisting.isEmpty ? null : visibleExisting.first;
    if (_quizPublished &&
        (existing == null
            ? true
            : !repository.questions.any(
                (question) => question.quizId == existing.id,
              ))) {
      _message(context.tr(
        _editingQuizType == 'PAST_EXAM'
            ? 'Add at least one question before publishing this Past Exam.'
            : 'Add at least one question before publishing this quiz.',
      ));
      return;
    }
    final quiz = DemoQuiz(
      id: existing?.id ?? 'quiz-${DateTime.now().microsecondsSinceEpoch}',
      subject: _questionSubject,
      grade: 'Grade $_quizGrade',
      title: title,
      chapter: chapter,
      durationMinutes: _quizDuration,
      isPublished: _quizPublished,
      createdAt: existing?.createdAt ?? DateTime.now(),
      createdBy: existing?.createdBy ??
          (context.read<AuthProvider>().user?.username ?? 'teacher_abay'),
      examType: _editingQuizType,
      examYear: _editingQuizType == 'PAST_EXAM' ? _quizExamYear : null,
      titleAm:
          _quizTitleAm.text.trim().isEmpty ? null : _quizTitleAm.text.trim(),
      chapterAm: _quizChapterAm.text.trim().isEmpty
          ? null
          : _quizChapterAm.text.trim(),
    );
    if (existing == null) {
      repository.addQuiz(quiz);
    } else {
      repository.updateQuiz(quiz);
    }
    setState(() {
      _selectedQuizId = quiz.id;
      _editingQuizId = null;
    });
    Navigator.pop(dialogContext);
    _message(context.tr(
      _editingQuizType == 'PAST_EXAM' ? 'Past Exam saved.' : 'Quiz saved.',
    ));
  }

  Future<void> _openManagedQuizDialog(
    DemoProvider repository, {
    DemoQuiz? quiz,
    String examType = 'CHAPTER_QUIZ',
  }) async {
    setState(() {
      _editingQuizType = quiz?.examType ?? examType;
      _editingQuizId = quiz?.id;
      _editingQuizQuestionId = null;
      _clearManagedQuizQuestionFields();
      _quizTitle.text = quiz?.title ?? '';
      _quizTitleAm.text = quiz?.titleAm ?? '';
      _quizChapter.text = quiz?.chapter ?? '';
      _quizChapterAm.text = quiz?.chapterAm ?? '';
      _quizGrade = quiz == null
          ? (_editingQuizType == 'PAST_EXAM' ? 8 : _quizGrade)
          : AppConstants.gradeLevel(quiz.grade);
      _quizDuration = quiz?.durationMinutes ?? 10;
      _quizPublished = quiz?.isPublished ?? false;
      _quizExamYear = quiz?.examYear ?? saamepPastExamYears.first;
      if (quiz != null) {
        _questionSubject = quiz.subject;
        _selectedSubject = quiz.subject;
        _selectedQuizId = quiz.id;
      }
    });

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(
            context.tr(_editingQuizType == 'PAST_EXAM'
                ? (quiz == null ? 'Create New Past Exam' : 'Edit Past Exam')
                : (quiz == null ? 'Create New Quiz' : 'Edit Quiz')),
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
                  DropdownButtonFormField<String>(
                    key: ValueKey('quiz-dialog-subject-$_questionSubject'),
                    isExpanded: true,
                    initialValue: _questionSubject,
                    decoration:
                        InputDecoration(labelText: context.tr('Subject')),
                    items: repository.subjects
                        .map((subject) => DropdownMenuItem(
                              value: subject,
                              child: Text(context.localizedSubject(subject)),
                            ))
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          _questionSubject = value;
                          _selectedSubject = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    key: ValueKey('quiz-dialog-grade-$_quizGrade'),
                    isExpanded: true,
                    initialValue: _quizGrade,
                    decoration: InputDecoration(labelText: context.tr('Grade')),
                    items: const [7, 8]
                        .map((grade) => DropdownMenuItem(
                              value: grade,
                              child: Text('${context.tr('Grade')} $grade'),
                            ))
                        .toList(),
                    onChanged: (grade) {
                      if (grade != null) {
                        setDialogState(() => _quizGrade = grade);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _quizTitle,
                    decoration: InputDecoration(labelText: context.tr('Title')),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _quizTitleAm,
                    decoration: InputDecoration(
                      labelText: context.tr('Title (Amharic)'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_editingQuizType == 'PAST_EXAM') ...[
                    DropdownButtonFormField<String>(
                      key: ValueKey('quiz-year-$_quizExamYear'),
                      isExpanded: true,
                      initialValue: _quizExamYear,
                      decoration:
                          InputDecoration(labelText: context.tr('Exam year')),
                      items: saamepPastExamYears
                          .map((year) => DropdownMenuItem(
                                value: year,
                                child: Text(context.localizedExamYear(year)),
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
                  TextField(
                    controller: _quizChapter,
                    decoration: InputDecoration(
                      labelText: context.tr(_editingQuizType == 'PAST_EXAM'
                          ? 'Exam focus'
                          : 'Chapter'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _quizChapterAm,
                    decoration: InputDecoration(
                      labelText: context.tr(_editingQuizType == 'PAST_EXAM'
                          ? 'Exam focus (Amharic)'
                          : 'Chapter (Amharic)'),
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    key: ValueKey('quiz-dialog-duration-$_quizDuration'),
                    isExpanded: true,
                    initialValue: _quizDuration,
                    decoration: InputDecoration(
                      labelText: context.tr('Duration (minutes)'),
                    ),
                    items: const [5, 10, 15, 30, 60]
                        .map((minutes) => DropdownMenuItem(
                              value: minutes,
                              child: Text('$minutes ${context.tr('minutes')}'),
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
                    title: Text(context.tr('Published')),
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
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => _saveManagedQuiz(repository, dialogContext),
              child: Text(
                context.tr(_editingQuizType == 'PAST_EXAM'
                    ? (quiz == null ? 'Create Past Exam' : 'Save Past Exam')
                    : (quiz == null ? 'Create quiz' : 'Save quiz')),
              ),
            ),
          ],
        ),
      ),
    );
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

  void _editManagedQuiz(DemoProvider repository, DemoQuiz quiz) {
    setState(() {
      _editingQuizId = quiz.id;
      _selectedQuizId = quiz.id;
      _questionSubject = quiz.subject;
      _selectedSubject = quiz.subject;
      _quizGrade = AppConstants.gradeLevel(quiz.grade);
      _editingQuizType = quiz.examType;
      _quizTitle.text = quiz.title;
      _quizTitleAm.text = quiz.titleAm ?? '';
      _quizChapter.text = quiz.chapter;
      _quizChapterAm.text = quiz.chapterAm ?? '';
      _quizDuration = quiz.durationMinutes;
      _quizPublished = quiz.isPublished;
    });
    _openManagedQuizDialog(repository, quiz: quiz);
  }

  void _cancelManagedQuizEdit() {
    setState(() {
      _editingQuizId = null;
      _quizTitle.clear();
      _quizTitleAm.clear();
      _quizChapter.clear();
      _quizChapterAm.clear();
      _quizPublished = false;
      _quizDuration = 10;
    });
  }

  void _clearManagedQuizQuestionFields() {
    _quizPrompt.clear();
    _quizPromptAm.clear();
    _quizExplanation.clear();
    _quizExplanationAm.clear();
    for (final option in _quizOptions) {
      option.clear();
    }
    for (final option in _quizOptionsAm) {
      option.clear();
    }
    _quizCorrectAnswer = 0;
  }

  void _saveManagedQuizQuestion(
    DemoProvider repository,
    DemoQuiz quiz,
  ) {
    if (_quizPrompt.text.trim().isEmpty ||
        _quizOptions.any((option) => option.text.trim().isEmpty)) {
      _message(context.tr('Please fill all required fields'));
      return;
    }
    final optionsAm =
        _quizOptionsAm.map((option) => option.text.trim()).toList();
    final question = DemoQuestion(
      id: _editingQuizQuestionId ?? '',
      subject: quiz.subject,
      grade: quiz.grade,
      chapter: quiz.chapter,
      prompt: _quizPrompt.text.trim(),
      options: _quizOptions.map((option) => option.text.trim()).toList(),
      correctIndex: _quizCorrectAnswer,
      explanation: _quizExplanation.text.trim(),
      assessmentType: quiz.examType == 'PAST_EXAM' ? 'Past Exam' : 'Quiz',
      quizId: quiz.id,
      chapterAm: quiz.chapterAm,
      promptAm:
          _quizPromptAm.text.trim().isEmpty ? null : _quizPromptAm.text.trim(),
      optionsAm:
          optionsAm.any((option) => option.isNotEmpty) ? optionsAm : null,
      explanationAm: _quizExplanationAm.text.trim().isEmpty
          ? null
          : _quizExplanationAm.text.trim(),
    );
    if (_editingQuizQuestionId == null) {
      repository.addQuestion(question);
    } else {
      repository.updateQuestion(question);
    }
    setState(() {
      _editingQuizQuestionId = null;
      _clearManagedQuizQuestionFields();
    });
    _message(context.tr(quiz.examType == 'PAST_EXAM'
        ? 'Past Exam question saved.'
        : 'Quiz question saved.'));
  }

  Future<void> _editMaterial(DemoMaterial material) async {
    final repository = context.read<DemoProvider?>();
    if (repository == null) return;
    if (_isBookMaterialType(material.kind)) {
      await _showBookEditor(
        repository,
        kind: material.kind,
        existing: material,
      );
      return;
    }

    _contentTabController.index = 3;
    setState(() {
      _editingMaterialId = material.id;
      _materialSubject = material.subject;
      _selectedSubject = material.subject;
      _materialKind =
          !material.hasFile && material.kind.toLowerCase().contains('pdf')
              ? 'Material'
              : _normalizeMaterialType(material.kind);
      _grade.text = _demoGrade(material.grade);
      _chapter.text = material.chapter;
      _chapterAm.text = material.chapterAm ?? '';
      _title.text = material.title;
      _titleAm.text = material.titleAm ?? '';
      _content.text = material.content;
      _contentAm.text = material.contentAm ?? '';
      _videoDescription.text = material.description ?? '';
      _videoDescriptionAm.text = material.descriptionAm ?? '';
      _videoDuration.text = material.durationSeconds?.toString() ?? '';
      _selectedSection = 0;
    });
  }

  Future<void> _deleteDemoMaterial(
    DemoProvider repository,
    DemoMaterial material,
  ) async {
    repository.deleteMaterial(material.id);
    if (material.fileStorageKey != null) {
      try {
        await deleteDemoBookFile(material.fileStorageKey!);
      } catch (error) {
        if (mounted) {
          _message(
              '${context.tr('Book removed, but local file cleanup failed')}: $error');
        }
        return;
      }
    }
    if (mounted) _message(context.tr('Book deleted.'));
  }

  void _editQuestion(DemoQuestion question) {
    _contentTabController.index =
        question.assessmentType == 'Past Exam' ? 2 : 1;
    setState(() {
      _editingQuestionId = question.id;
      _questionSubject = question.subject;
      _selectedSubject = question.subject;
      _selectedQuizId = question.quizId;
      _quizGrade = AppConstants.gradeLevel(question.grade);
      _grade.text = _demoGrade(question.grade);
      _chapter.text = question.chapter;
      _chapterAm.text = question.chapterAm ?? '';
      _prompt.text = question.prompt;
      _promptAm.text = question.promptAm ?? '';
      _explanation.text = question.explanation;
      _explanationAm.text = question.explanationAm ?? '';
      _correctAnswer = question.correctIndex;
      for (var index = 0; index < _options.length; index++) {
        _options[index].text =
            index < question.options.length ? question.options[index] : '';
        _optionsAm[index].text =
            question.optionsAm != null && index < question.optionsAm!.length
                ? question.optionsAm![index]
                : '';
      }
      _selectedSection = 0;
    });
  }

  void _cancelMaterialEdit() {
    setState(() {
      _editingMaterialId = null;
      _title.clear();
      _titleAm.clear();
      _content.clear();
      _contentAm.clear();
      _videoDescription.clear();
      _videoDescriptionAm.clear();
      _videoDuration.clear();
      _chapter.clear();
      _chapterAm.clear();
      _grade.text = AppConstants.defaultGrade;
      _materialKind = 'Textbook';
    });
  }

  void _cancelQuestionEdit() {
    setState(() {
      _editingQuestionId = null;
      _prompt.clear();
      _promptAm.clear();
      _explanation.clear();
      _explanationAm.clear();
      _chapter.clear();
      _chapterAm.clear();
      _grade.text = AppConstants.defaultGrade;
      for (final option in _options) {
        option.clear();
      }
      for (final option in _optionsAm) {
        option.clear();
      }
      _correctAnswer = 0;
    });
  }

  String _normalizeMaterialType(String value) {
    final normalized = value.toLowerCase();
    if (normalized.contains('youtube') || normalized.contains('video url')) {
      return 'Video URL';
    }
    if (normalized.contains('textbook')) return 'Textbook';
    if (normalized.contains('reference') ||
        normalized.contains('recommendation')) {
      return 'Recommendation Book';
    }
    if (normalized.contains('curriculum')) return 'Curriculum Material';
    if (normalized.contains('past exam')) return 'Past Exam';
    if (normalized == 'material') return 'Material';
    return 'PDF Notes';
  }

  Future<void> _confirmDelete(
    String prompt,
    FutureOr<void> Function() onConfirm,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.tr('Confirm delete')),
        content: Text(context.tr(prompt)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('Delete')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await onConfirm();
  }

  Future<void> _switchDemoActor(BuildContext context) async {
    try {
      await context.read<AuthProvider>().logout();
    } on AuthFailure catch (failure) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
      }
    } finally {
      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
      }
    }
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _ParentDashboard extends StatefulWidget {
  const _ParentDashboard({required this.username});

  final String username;

  @override
  State<_ParentDashboard> createState() => _ParentDashboardState();
}

class _ParentDashboardState extends State<_ParentDashboard> {
  final _studentUsername = TextEditingController();
  int _selectedTab = 0;
  String? _selectedChildUsername;

  @override
  void dispose() {
    _studentUsername.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<DemoProvider?>();
    if (repository == null) return const SizedBox.shrink();
    final parent = context.watch<AuthProvider>().user;
    final appearance = context.watch<AppearanceProvider>();
    final activeLinks = repository.parentLinks
        .where((item) =>
            item.parentUsername == widget.username &&
            item.status == AccountStatus.active)
        .toList(growable: false);
    final linkedUsernames =
        activeLinks.map((link) => link.studentUsername).toSet();
    final children = repository.accounts
        .where((account) => linkedUsernames.contains(account.user.username))
        .toList(growable: false);
    final pending = repository.parentLinks.any((item) =>
        item.parentUsername == widget.username &&
        item.status == AccountStatus.pending);
    final rejected = repository.parentLinks.any((item) =>
        item.parentUsername == widget.username &&
        item.status == AccountStatus.suspended);
    const blue = Color(0xFF059669);
    final theme = Theme.of(context);
    final dark = appearance.darkMode;

    return Theme(
      data: theme.copyWith(
        scaffoldBackgroundColor:
            dark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        colorScheme: theme.colorScheme.copyWith(
          brightness: dark ? Brightness.dark : Brightness.light,
          primary: blue,
          onPrimary: Colors.white,
          surface: dark ? const Color(0xFF1E293B) : Colors.white,
        ),
        appBarTheme: theme.appBarTheme.copyWith(
          backgroundColor: blue,
          foregroundColor: Colors.white,
          elevation: 0,
          titleTextStyle: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        cardTheme: theme.cardTheme.copyWith(
          color: dark ? const Color(0xFF1E293B) : Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: dark ? const Color(0xFF334155) : const Color(0xFFE2E8F0),
            ),
          ),
        ),
        navigationBarTheme: theme.navigationBarTheme.copyWith(
          backgroundColor: dark ? const Color(0xFF1E293B) : Colors.white,
          indicatorColor: const Color(0xFFECFDF5),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        ),
      ),
      child: Scaffold(
        appBar: DashboardChromeHeader(
          title: context.tr('Parent Dashboard'),
          sections: _parentTabs,
          selectedIndex: _selectedTab,
          menuTooltip: context.tr('Open parent navigation'),
          onSectionSelected: (index) => setState(() => _selectedTab = index),
          onSignOut: () => unawaited(_confirmParentLogout()),
          showMenuButton: true,
          actions: [
            IconButton(
              tooltip: context.tr(
                appearance.highContrast
                    ? 'Turn high contrast off'
                    : 'Turn high contrast on',
              ),
              onPressed: () => unawaited(
                appearance
                    .setHighContrast(!appearance.highContrast)
                    .catchError((Object error) {
                  if (context.mounted) _message(error.toString());
                }),
              ),
              icon: const Icon(Icons.contrast_outlined),
            ),
            IconButton(
              tooltip: context.tr('Refresh'),
              onPressed: () {
                repository.refresh();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(context.tr('Dashboard refreshed.'))),
                );
              },
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: DashboardChromeBody(
          child: SafeArea(
            child: switch (_selectedTab) {
              0 => _buildChildren(children, pending, rejected),
              1 => _buildProgress(repository, children),
              2 => _buildStudyPlans(repository, children),
              _ => _buildProfile(parent, repository),
            },
          ),
        ),
        drawer: Drawer(
          child: SafeArea(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                DrawerHeader(
                  decoration: const BoxDecoration(color: blue),
                  child: Align(
                    alignment: Alignment.bottomLeft,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.family_restroom,
                            color: Colors.white, size: 32),
                        const SizedBox(height: 6),
                        Text(
                          context.tr('SAAMEP - Parent'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          parent?.fullName ?? widget.username,
                          style: const TextStyle(color: Colors.white),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ),
                for (var index = 0; index < _parentTabs.length; index++)
                  ListTile(
                    leading: Icon(_parentTabIcons[index]),
                    title: Text(context.tr(_parentTabs[index])),
                    selected: _selectedTab == index,
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _selectedTab = index);
                    },
                  ),
                if (children.isNotEmpty) ...[
                  const Divider(),
                  for (final child in children)
                    ListTile(
                      leading: const Icon(Icons.school_outlined),
                      title: Text(child.user.username.toUpperCase()),
                      subtitle: Text(context.tr('View child progress')),
                      onTap: () {
                        Navigator.pop(context);
                        setState(() {
                          _selectedChildUsername = child.user.username;
                          _selectedTab = 1;
                        });
                      },
                    ),
                ],
                const Divider(),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(context.tr('Logout')),
                  onTap: () {
                    Navigator.pop(context);
                    unawaited(_confirmParentLogout());
                  },
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: DashboardChromeFooter(
          child: NavigationBar(
            selectedIndex: _selectedTab,
            onDestinationSelected: (index) =>
                setState(() => _selectedTab = index),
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
          ),
        ),
      ),
    );
  }

  Widget _buildChildren(
    List<DemoAccount> children,
    bool pending,
    bool rejected,
  ) {
    final parent = context.watch<AuthProvider>().user;
    final parentId = parent?.parentIdCode ??
        (widget.username.toLowerCase() == 'parent_mengstu'
            ? 'MAU-PARENT-001'
            : parent?.id ?? widget.username);
    if (children.isNotEmpty) {
      return ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.badge_outlined),
              title: Text(context.tr('Parent ID')),
              subtitle: Text(parentId),
            ),
          ),
          for (final child in children) _childProfileCard(child),
          const SizedBox(height: 4),
          _linkChildCard(pending: pending, rejected: rejected),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Card(
          child: ListTile(
            leading: const Icon(Icons.badge_outlined),
            title: Text(context.tr('Parent ID')),
            subtitle: Text(parentId),
          ),
        ),
        _WelcomeCard(
          title: context.tr('Link your child'),
          subtitle:
              context.tr('Family insights appear after the link is approved.'),
          icon: Icons.family_restroom,
        ),
        const SizedBox(height: 16),
        if (pending)
          Card(
            child: ListTile(
              leading: Icon(Icons.hourglass_top),
              title: Text(context.tr('Parent–student link pending')),
              subtitle:
                  Text(context.tr('System Admin must verify the request.')),
            ),
          ),
        if (rejected)
          Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text(context.tr('Previous link request was rejected')),
              subtitle: Text(context.tr('You can submit a new request below.')),
            ),
          ),
        _linkChildCard(pending: pending, rejected: rejected),
      ],
    );
  }

  Widget _linkChildCard({required bool pending, required bool rejected}) =>
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('+ Link Child by Username'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              if (pending)
                Text(
                  context
                      .tr('A link request is pending System Admin approval.'),
                  style: TextStyle(color: Color(0xFF9A6700)),
                )
              else if (rejected)
                Text(
                  context.tr(
                      'The previous request was rejected; you may request again.'),
                  style: TextStyle(color: Color(0xFFB42318)),
                )
              else
                Text(context.tr('Enter the student’s exact username.')),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _showLinkChildDialog,
                icon: const Icon(Icons.link),
                label: Text(context.tr('Link Child by Username')),
              ),
            ],
          ),
        ),
      );

  Widget _childProfileCard(DemoAccount child) {
    final words = child.user.fullName.trim().split(RegExp(r'\s+'));
    final initials = words
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word[0].toUpperCase())
        .join();
    final childResults =
        context.read<DemoProvider?>()!.resultsFor(child.user.username);
    final atRiskCount = childResults
        .where((result) =>
            result.percentage < context.read<DemoProvider?>()!.atRiskThreshold)
        .length;
    final readiness = childResults.isEmpty
        ? null
        : childResults.fold<int>(0, (sum, result) => sum + result.percentage) ~/
            childResults.length;
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF2468F2), Color(0xFF2048B9)],
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Color(0xFF2468F2),
                      fontSize: 24,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        child.user.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '@${child.user.username} • ${context.tr('Student')}',
                        style: TextStyle(color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
            child: Column(
              children: [
                _childProfileDetail(
                  Icons.school_outlined,
                  'School',
                  context.tr(child.user.school),
                ),
                _childProfileDetail(
                  Icons.book_outlined,
                  'Grade',
                  context.tr(_childGrade(child)),
                ),
                _childProfileDetail(
                  Icons.people_alt_outlined,
                  'Section',
                  context.tr(_childSection(child)),
                ),
                _childProfileDetail(
                  Icons.person_outline,
                  'Gender',
                  child.gender ?? context.tr('Not provided'),
                ),
                _childProfileDetail(
                  Icons.insights_outlined,
                  'Readiness',
                  readiness == null ? context.tr('Not Started') : '$readiness%',
                ),
                if (atRiskCount > 0)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFE9E7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${context.tr('At-Risk Alert (< 50%)')} • $atRiskCount ${context.tr(atRiskCount == 1 ? 'assessment' : 'assessments')}',
                      style: const TextStyle(
                        color: Color(0xFFB42318),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () => setState(() {
                          _selectedChildUsername = child.user.username;
                          _selectedTab = 1;
                        }),
                        icon: const Icon(Icons.analytics_outlined, size: 16),
                        label: Text(context.tr('View Progress')),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: const TextStyle(fontSize: 12),
                        ),
                        onPressed: () => setState(() {
                          _selectedChildUsername = child.user.username;
                          _selectedTab = 2;
                        }),
                        icon: const Icon(
                          Icons.calendar_month_outlined,
                          size: 16,
                        ),
                        label: Text(context.tr('Study Plan')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _childProfileDetail(IconData icon, String label, String value) =>
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Icon(icon, color: const Color(0xFF2468F2), size: 19),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.tr(label),
                    style: const TextStyle(
                      color: Color(0xFF7B8190),
                      fontSize: 11,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF202432),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );

  String _childGrade(DemoAccount child) {
    final gradeSection = child.gradeSection?.trim() ?? '';
    if (gradeSection.isEmpty) return 'N/A';
    final separator = gradeSection.indexOf('/');
    return (separator < 0 ? gradeSection : gradeSection.substring(0, separator))
        .trim();
  }

  String _childSection(DemoAccount child) {
    final gradeSection = child.gradeSection?.trim() ?? '';
    final separator = gradeSection.indexOf('/');
    if (!child.gradeVerified || separator < 0) return 'N/A';
    final section = gradeSection
        .substring(separator + 1)
        .trim()
        .replaceFirst(RegExp(r'^section\s*', caseSensitive: false), '');
    return section.isEmpty ? 'N/A' : section;
  }

  Widget _buildProgress(DemoProvider repository, List<DemoAccount> children) {
    if (children.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: _EmptyCard(
              message: context.tr('Link a child to view learning progress.')),
        ),
      );
    }
    final selected = children
            .where((child) => child.user.username == _selectedChildUsername)
            .firstOrNull ??
        children.first;
    final results = repository.resultsFor(selected.user.username);
    final lowScore = results.any(
      (result) => result.percentage < repository.atRiskThreshold,
    );
    final excellent = results.where((result) => result.percentage >= 80).length;
    final good = results
        .where((result) =>
            result.percentage >= repository.atRiskThreshold &&
            result.percentage < 80)
        .length;
    final atRisk = results
        .where((result) => result.percentage < repository.atRiskThreshold)
        .length;
    final average = results.isEmpty
        ? 0
        : results.fold<int>(0, (sum, result) => sum + result.percentage) ~/
            results.length;
    final startedSubjects = repository.subjects
        .where((subject) => results.any((result) => result.subject == subject))
        .toSet();
    final weakSubjects = startedSubjects
        .where((subject) =>
            repository.masteryFor(selected.user.username, subject) <
            repository.atRiskThreshold)
        .toList(growable: false);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(context.tr('Progress'),
            style: Theme.of(context).textTheme.headlineSmall),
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
        const SizedBox(height: 8),
        if (children.length > 1)
          DropdownButtonFormField<String>(
            key: ValueKey('parent-child-${selected.user.username}'),
            initialValue: selected.user.username,
            isExpanded: true,
            decoration: InputDecoration(labelText: context.tr('Child')),
            items: children
                .map((child) => DropdownMenuItem(
                      value: child.user.username,
                      child: Text(child.user.username.toUpperCase()),
                    ))
                .toList(),
            onChanged: (value) => setState(() {
              _selectedChildUsername = value;
            }),
          ),
        _WelcomeCard(
          title: '${selected.user.fullName}’s ${context.tr('progress')}',
          subtitle:
              '@${selected.user.username} • ${context.tr(selected.gradeSection ?? 'Grade not set')}',
          icon: Icons.family_restroom,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _parentMetric(
                context.tr('Overall Readiness'),
                results.isEmpty ? context.tr('Not Started') : '$average%',
                Icons.insights),
            _parentMetric(
                context.tr('Attempts'), '${results.length}', Icons.assignment),
            _parentMetric(
                context.tr('Excellent'), '$excellent', Icons.emoji_events),
            _parentMetric(context.tr('Good'), '$good', Icons.trending_up),
            _parentMetric(
                context.tr('At-Risk'), '$atRisk', Icons.warning_amber),
          ],
        ),
        if (lowScore) ...[
          const SizedBox(height: 12),
          Card(
            color: const Color(0xFFFFF1F0),
            child: ListTile(
              leading: const Icon(
                Icons.warning_amber_rounded,
                color: Color(0xFFDC2626),
              ),
              title: Text(context.tr('Learning support recommended')),
              subtitle: Text(
                '${context.tr('A recent quiz score is below')} ${repository.atRiskThreshold}%. ${context.tr('Review the study plan.')}',
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Text(context.tr('Subject mastery'),
            style: Theme.of(context).textTheme.titleLarge),
        for (final subject in repository.subjects)
          _MasteryBar(
            subject: subject,
            value: repository.masteryFor(selected.user.username, subject),
            started: results.any((result) => result.subject == subject),
            threshold: repository.atRiskThreshold,
          ),
        const SizedBox(height: 12),
        Text(context.tr('Chapter Mastery Map'),
            style: Theme.of(context).textTheme.titleLarge),
        for (final subject in repository.subjects)
          ExpansionTile(
            title: Text(context.localizedSubject(subject)),
            subtitle: Text(
              results.any((result) => result.subject == subject)
                  ? context.tr('Results available')
                  : context.tr('Not Started'),
            ),
            children: [
              for (final result in results.where(
                (result) => result.subject == subject,
              ))
                for (final chapter in result.weakChapters)
                  ListTile(
                    dense: true,
                    title: Text(_localizedChapter(context, chapter)),
                    trailing: Text('${result.percentage}%'),
                  ),
              if (!results.any((result) => result.subject == subject))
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
        const SizedBox(height: 18),
        Text(context.tr('Recent Quiz & Past Exam Attempts'),
            style: Theme.of(context).textTheme.titleLarge),
        if (results.isEmpty)
          _EmptyCard(
            message: context.tr('No completed practice quizzes are available.'),
          )
        else
          for (final result in results.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                  '${_localizedDemoResultTitle(context, repository, result)} • ${context.localizedSubject(result.subject)}'),
              subtitle: Text(
                '${result.score} ${context.tr('of')} ${result.total} ${context.tr('correct')} • ${result.completedAt.toLocal().toString().split('.').first}',
              ),
              trailing: Text('${result.percentage}%'),
            ),
      ],
    );
  }

  Widget _parentMetric(String title, String value, IconData icon) => SizedBox(
        width: (MediaQuery.sizeOf(context).width - 56) / 2,
        child: Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(icon, color: const Color(0xFF2468F2)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value,
                          style: const TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 18)),
                      Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _buildStudyPlans(
    DemoProvider repository,
    List<DemoAccount> children,
  ) {
    if (children.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: _EmptyCard(
              message: context.tr('Link a child to view study plans.')),
        ),
      );
    }
    final selected = children
            .where((child) => child.user.username == _selectedChildUsername)
            .firstOrNull ??
        children.first;
    final inScope = selected.user.school == 'MAU Community School' &&
        _demoGrade(selected.gradeSection) == 'Grade 8';
    final plans = inScope
        ? repository
            .plansFor(selected.user.username)
            .where((plan) => plan.grade == 'Grade 8')
            .toList()
        : const <DemoStudyPlan>[];
    final lowScore = inScope &&
        repository.resultsFor(selected.user.username).any(
              (result) => result.percentage < 50,
            );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1120),
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(context.tr('Study Plans'),
                style: Theme.of(context).textTheme.headlineSmall),
            Align(
              alignment: Alignment.centerLeft,
              child: Chip(
                avatar: Icon(Icons.school_outlined, size: 18),
                label: Text(context.tr('Grade 8 • MAU Community School')),
              ),
            ),
            const SizedBox(height: 8),
            if (children.length > 1)
              DropdownButtonFormField<String>(
                key: ValueKey('parent-plan-child-${selected.user.username}'),
                initialValue: selected.user.username,
                isExpanded: true,
                decoration: InputDecoration(labelText: context.tr('Child')),
                items: children
                    .map((child) => DropdownMenuItem(
                          value: child.user.username,
                          child: Text(child.user.username.toUpperCase()),
                        ))
                    .toList(),
                onChanged: (value) => setState(() {
                  _selectedChildUsername = value;
                }),
              ),
            if (plans.isEmpty && lowScore)
              const _StudyPlanCard(plan: null)
            else if (plans.isEmpty)
              _EmptyCard(
                message: context
                    .tr('No teacher-assigned study plans are available yet.'),
              )
            else
              ...plans.reversed.map(
                (plan) => _StudyPlanCard(plan: plan, readOnly: true),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildProfile(
    AuthUserEntity? authParent,
    DemoProvider repository,
  ) {
    final parent = repository.accounts
            .where((account) => account.user.username == widget.username)
            .firstOrNull
            ?.user ??
        authParent;
    final links = repository.parentLinks;
    final linkedCount = links
        .where((link) =>
            link.parentUsername == widget.username &&
            link.status == AccountStatus.active)
        .length;
    final appearance = context.watch<AppearanceProvider>();
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: parent?.fullName ?? widget.username,
          subtitle:
              '${context.tr('Parent Profile')} • ${context.tr(parent?.school ?? 'MAU Community School')}',
          icon: Icons.person_outline,
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: const Icon(Icons.badge_outlined),
                title: Text(context.tr('Parent ID')),
                subtitle:
                    Text(parent?.parentIdCode ?? parent?.id ?? widget.username),
              ),
              ListTile(
                leading: const Icon(Icons.alternate_email),
                title: Text(context.tr('Username')),
                subtitle: Text(widget.username),
              ),
              ListTile(
                leading: const Icon(Icons.family_restroom),
                title: Text(context.tr('Relation')),
                subtitle: Text(
                  parent?.relation ?? context.tr('Not set'),
                ),
              ),
              ListTile(
                leading: Icon(Icons.verified_user_outlined),
                title: Text(context.tr('Role & status')),
                subtitle: Text(context.tr('Parent • Active')),
              ),
              ListTile(
                leading: Icon(Icons.location_city_outlined),
                title: Text(context.tr('School')),
                subtitle: Text(context.tr('MAU Community School')),
              ),
              ListTile(
                leading: const Icon(Icons.family_restroom),
                title: Text(context.tr('Linked children')),
                subtitle: Text('$linkedCount'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: () => _editParentProfile(parent),
          icon: const Icon(Icons.edit_outlined),
          label: Text(context.tr('Edit Profile')),
        ),
        Card(
          child: Column(
            children: [
              ListTile(
                leading: Icon(Icons.security_outlined),
                title: Text(context.tr('Account Security')),
                subtitle: Text(context.tr(
                    'Update your recovery question or change your password.')),
              ),
              ListTile(
                leading: const Icon(Icons.help_outline),
                title: Text(context.tr('Security Question & Answer')),
                trailing: const Icon(Icons.chevron_right),
                onTap: _editParentSecurityQuestion,
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline),
                title: Text(context.tr('Change Password')),
                trailing: const Icon(Icons.chevron_right),
                onTap: _changeParentPassword,
              ),
            ],
          ),
        ),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.dark_mode_outlined),
                title: Text(context.tr('Dark Mode')),
                value: appearance.darkMode,
                onChanged: (value) => unawaited(
                  appearance.setDarkMode(value).catchError((Object error) {
                    if (context.mounted) _message(error.toString());
                  }),
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.contrast_outlined),
                title: Text(context.tr('High-Contrast Mode')),
                value: appearance.highContrast,
                onChanged: (value) => unawaited(
                  appearance.setHighContrast(value).catchError((Object error) {
                    if (context.mounted) _message(error.toString());
                  }),
                ),
              ),
            ],
          ),
        ),
        FilledButton.icon(
          onPressed: _confirmParentLogout,
          icon: const Icon(Icons.logout),
          label: Text(context.tr('Logout')),
        ),
      ],
    );
  }

  Future<void> _editParentProfile(AuthUserEntity? parent) async {
    final name = TextEditingController(text: parent?.fullName ?? '');
    final relation = TextEditingController(text: parent?.relation ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.tr('Edit Parent Profile')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: name,
              autofocus: true,
              decoration:
                  InputDecoration(labelText: dialogContext.tr('Full Name')),
            ),
            TextField(
              controller: relation,
              decoration:
                  InputDecoration(labelText: dialogContext.tr('Relation')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (name.text.trim().isEmpty || relation.text.trim().isEmpty) {
                return;
              }
              Navigator.pop(dialogContext, true);
            },
            child: Text(dialogContext.tr('Save')),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      final success = await context.read<AuthProvider>().updateParentProfile(
            fullName: name.text,
            relation: relation.text,
          );
      if (mounted) {
        _message(success
            ? context.tr('Parent profile updated.')
            : context.read<AuthProvider>().errorMessage ??
                context.tr('Could not update the profile.'));
      }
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
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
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
                    labelText: context.tr('New security answer')),
              ),
              const SizedBox(height: 8),
              Text(context.tr('Your saved answer will never be shown again.')),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: answer.text.trim().length < 2
                  ? null
                  : () => Navigator.pop(dialogContext, true),
              child: Text(context.tr('Save')),
            ),
          ],
        ),
      ),
    );
    if (saved == true && mounted) {
      final success =
          await context.read<AuthProvider>().updateParentSecurityQuestion(
                securityQuestion: question,
                securityAnswer: answer.text,
              );
      if (mounted) {
        _message(success
            ? context.tr('Security question updated.')
            : context.read<AuthProvider>().errorMessage ??
                context.tr('Could not update the security question.'));
      }
    }
    answer.dispose();
  }

  Future<void> _changeParentPassword() async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirmed = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.tr('Change Password')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: current,
              obscureText: true,
              decoration: InputDecoration(
                  labelText: dialogContext.tr('Current password')),
            ),
            TextField(
              controller: next,
              obscureText: true,
              decoration:
                  InputDecoration(labelText: dialogContext.tr('New password')),
            ),
            TextField(
              controller: confirmed,
              obscureText: true,
              decoration: InputDecoration(
                  labelText: dialogContext.tr('Confirm new password')),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.tr('Update')),
          ),
        ],
      ),
    );
    if (saved == true && mounted) {
      if (next.text != confirmed.text || next.text.length < 12) {
        _message(context
            .tr('New passwords must match and be at least 12 characters.'));
      } else {
        final success = await context.read<AuthProvider>().changeParentPassword(
              currentPassword: current.text,
              newPassword: next.text,
            );
        if (mounted) {
          _message(success
              ? context.tr('Password updated.')
              : context.read<AuthProvider>().errorMessage ??
                  context.tr('Could not update the password.'));
        }
      }
    }
    current.dispose();
    next.dispose();
    confirmed.dispose();
  }

  Future<void> _confirmParentLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(dialogContext.tr('Log out?')),
        content: Text(dialogContext.tr(
            'This will end the session and clear the active account from this shared device.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(dialogContext.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(dialogContext.tr('Logout')),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _logoutParent(context);
    }
  }

  Future<void> _requestLink() async {
    final username =
        _studentUsername.text.trim().replaceFirst(RegExp(r'^@'), '');
    if (username.isEmpty) {
      _message(context.tr('Enter the student username.'));
      return;
    }
    try {
      context.read<DemoProvider?>()!.requestParentLink(
            parentUsername: widget.username,
            studentUsername: username,
          );
      _studentUsername.clear();
      _message(context.tr('Link request sent for Admin verification.'));
    } on AuthFailure catch (failure) {
      _message(failure.message);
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

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value)));
  }

  Future<void> _logoutParent(BuildContext context) async {
    try {
      await context.read<AuthProvider>().logout();
    } on AuthFailure catch (failure) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(failure.message)),
        );
      }
    } finally {
      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
          (route) => false,
        );
      }
    }
  }
}

class _AdminDashboard extends StatefulWidget {
  const _AdminDashboard({required this.username});

  final String username;

  @override
  State<_AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<_AdminDashboard> {
  final _teacherName = TextEditingController();
  final _teacherUsername = TextEditingController();
  final _teacherPassword = TextEditingController(text: 'password123');

  @override
  void dispose() {
    _teacherName.dispose();
    _teacherUsername.dispose();
    _teacherPassword.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final repository = context.watch<DemoProvider?>();
    if (repository == null) return const SizedBox.shrink();
    final pending = repository.accounts
        .where((account) => account.user.status == AccountStatus.pending)
        .toList();
    final activeCount = repository.accounts
        .where((account) => account.user.status == AccountStatus.active)
        .length;
    final atRiskCount = repository.quizResults
        .where((result) => result.percentage < repository.atRiskThreshold)
        .length;

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _WelcomeCard(
          title: context.tr('School administration'),
          subtitle: context
              .tr('Manage demo accounts and school-wide learning activity'),
          icon: Icons.admin_panel_settings,
        ),
        const SizedBox(height: 18),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _MetricCard(
                label: context.tr('Total accounts'),
                value: '${repository.accounts.length}'),
            _MetricCard(
                label: context.tr('Active accounts'), value: '$activeCount'),
            _MetricCard(
                label: context.tr('Pending approval'),
                value: '${pending.length}'),
            _MetricCard(
                label: context.tr('At-risk quiz results'),
                value: '$atRiskCount'),
          ],
        ),
        const SizedBox(height: 22),
        Text(context.tr('Pending account approval'),
            style: Theme.of(context).textTheme.titleLarge),
        if (pending.isEmpty)
          _EmptyCard(
              message: context.tr('No accounts are waiting for approval.'))
        else
          ...pending.map(
            (account) => Card(
              child: ListTile(
                title: Text(account.user.fullName),
                subtitle: Text(
                    '@${account.user.username} • ${context.tr(account.user.role.label)}'),
                trailing: Wrap(
                  spacing: 4,
                  children: [
                    IconButton(
                      tooltip: context.tr('Approve account'),
                      onPressed: () => repository.setAccountStatus(
                        account.user.username,
                        AccountStatus.active,
                      ),
                      icon: Icon(
                        Icons.check_circle,
                        color: Theme.of(context).colorScheme.secondary,
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('Reject account'),
                      onPressed: () => repository.setAccountStatus(
                        account.user.username,
                        AccountStatus.suspended,
                      ),
                      icon: Icon(
                        Icons.cancel_outlined,
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 22),
        Text(context.tr('Create teacher account'),
            style: Theme.of(context).textTheme.titleLarge),
        TextField(
          controller: _teacherName,
          decoration:
              InputDecoration(labelText: context.tr('Teacher full name')),
        ),
        TextField(
          controller: _teacherUsername,
          decoration: InputDecoration(labelText: context.tr('Username')),
        ),
        TextField(
          controller: _teacherPassword,
          decoration:
              InputDecoration(labelText: context.tr('Initial password')),
        ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: FilledButton.icon(
            onPressed: () => _createTeacher(repository),
            icon: const Icon(Icons.person_add_alt),
            label: Text(context.tr('Create teacher')),
          ),
        ),
        const SizedBox(height: 22),
        Text(context.tr('User management'),
            style: Theme.of(context).textTheme.titleLarge),
        ...repository.accounts.map(
          (account) => Card(
            child: ListTile(
              title: Text(account.user.fullName),
              subtitle: Text(
                '@${account.user.username} • ${context.tr(account.user.role.label)} • ${context.tr(account.user.status == AccountStatus.active ? 'Active' : account.user.status == AccountStatus.pending ? 'Pending' : 'Suspended')}',
              ),
              trailing: Wrap(
                spacing: 0,
                children: [
                  IconButton(
                    tooltip: context.tr('Reset password to password123'),
                    onPressed: () {
                      repository.resetPassword(
                          account.user.username, 'password123');
                      _message(context.tr('Password reset to password123.'));
                    },
                    icon: const Icon(Icons.lock_reset),
                  ),
                  if (account.user.username != widget.username)
                    IconButton(
                      tooltip: account.user.status == AccountStatus.active
                          ? context.tr('Suspend account')
                          : context.tr('Activate account'),
                      onPressed: () => repository.setAccountStatus(
                        account.user.username,
                        account.user.status == AccountStatus.active
                            ? AccountStatus.suspended
                            : AccountStatus.active,
                      ),
                      icon: Icon(
                        account.user.status == AccountStatus.active
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _createTeacher(DemoProvider repository) {
    if (_teacherName.text.trim().isEmpty ||
        _teacherUsername.text.trim().isEmpty ||
        _teacherPassword.text.length < 6) {
      _message(context.tr(
        'Enter a name, username, and password of at least 6 characters.',
      ));
      return;
    }
    try {
      repository.createTeacher(
        fullName: _teacherName.text.trim(),
        username: _teacherUsername.text.trim(),
        password: _teacherPassword.text,
      );
      _teacherName.clear();
      _teacherUsername.clear();
      _message(context.tr('Teacher account created and active.'));
    } on AuthFailure catch (failure) {
      _message(failure.message);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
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
        child: ListTile(
          contentPadding: const EdgeInsets.all(14),
          leading: CircleAvatar(child: Icon(icon)),
          title: Text(title, style: Theme.of(context).textTheme.titleLarge),
          subtitle: Text(
            subtitle,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
}

class _DemoAnalyticsHeading extends StatelessWidget {
  const _DemoAnalyticsHeading({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(subtitle),
          ],
        ),
      );
}

class _DemoAnalyticsScore {
  const _DemoAnalyticsScore({
    required this.subject,
    required this.label,
    required this.score,
    required this.attempts,
  });

  final String subject;
  final String label;
  final double score;
  final int attempts;

  String get status => _demoAnalyticsStatus(score, attempts);

  Color get color => _demoAnalyticsColor(score, attempts);
}

class _DemoMetricCard extends StatelessWidget {
  const _DemoMetricCard({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value, style: Theme.of(context).textTheme.titleMedium),
                    Text(label),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _DemoReadinessCard extends StatelessWidget {
  const _DemoReadinessCard({required this.score, required this.attempts});

  final double score;
  final int attempts;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 54,
                height: 54,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: (score / 100).clamp(0, 1).toDouble(),
                      color: _demoAnalyticsColor(score, attempts),
                      backgroundColor: const Color(0xFFE5E7EB),
                      strokeWidth: 6,
                    ),
                    Text('${score.round()}%',
                        style: const TextStyle(fontSize: 12)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.tr('Ministry Exam Readiness'),
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    if (attempts == 0) Text(context.tr('No past exams yet')),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
}

class _DemoAnalyticsChartCard extends StatelessWidget {
  const _DemoAnalyticsChartCard({
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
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

class _DemoAnalyticsBar extends StatelessWidget {
  const _DemoAnalyticsBar({required this.score});

  final _DemoAnalyticsScore score;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: Text(context.localizedSubject(score.label),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: LinearProgressIndicator(
                value: (score.score / 100).clamp(0, 1).toDouble(),
                color: score.color,
                backgroundColor: const Color(0xFFE5E7EB),
                minHeight: 10,
              ),
            ),
            const SizedBox(width: 8),
            Text('${score.score.round()}%'),
          ],
        ),
      );
}

class _DemoMasteryDistribution extends StatelessWidget {
  const _DemoMasteryDistribution({
    required this.excellent,
    required this.good,
    required this.atRisk,
  });

  final int excellent;
  final int good;
  final int atRisk;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Row(
            children: [
              _label(
                  context.tr('Excellent'), excellent, const Color(0xFF15803D)),
              _label(context.tr('Good'), good, const Color(0xFFD97706)),
              _label(context.tr('At-Risk'), atRisk, const Color(0xFFDC2626)),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                if (excellent + good + atRisk == 0)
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

  Widget _label(String text, int count, Color color) => Expanded(
        child: Text(
          '$text $count',
          style: TextStyle(fontSize: 12, color: color),
        ),
      );
}

class _DemoScoreTrendPainter extends CustomPainter {
  const _DemoScoreTrendPainter(this.values, this.color);

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final points = [
      for (var index = 0; index < values.length; index++)
        Offset(
          values.length == 1
              ? size.width / 2
              : size.width * index / (values.length - 1),
          size.height - values[index].clamp(0, 100) / 100 * size.height,
        ),
    ];
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    if (points.length == 1) {
      canvas.drawCircle(points.first, 4, Paint()..color = color);
      return;
    }
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(path, paint);
    for (final point in points) {
      canvas.drawCircle(point, 3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _DemoScoreTrendPainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

class _DemoSubjectMasteryTile extends StatelessWidget {
  const _DemoSubjectMasteryTile({
    required this.subject,
    required this.score,
    required this.attempts,
    required this.chapters,
  });

  final String subject;
  final double score;
  final int attempts;
  final List<_DemoAnalyticsScore> chapters;

  @override
  Widget build(BuildContext context) {
    final color = _demoAnalyticsColor(score, attempts);
    final status = _demoAnalyticsStatus(score, attempts);
    return Card(
      child: ExpansionTile(
        key: ValueKey('demo-mastery-subject-$subject'),
        title: Text(
          context.localizedSubject(subject),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(
            value: (score / 100).clamp(0, 1).toDouble(),
            color: color,
            backgroundColor: const Color(0xFFE5E7EB),
          ),
        ),
        trailing: _DemoStatusPill(status: status, color: color),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          if (chapters.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(context.tr('No chapters attempted yet.')),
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
                      '${context.localizedContent(chapter.label)} · ${chapter.score.round()}% · '
                      '${context.tr(chapter.status)}',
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

class _DemoStatusPill extends StatelessWidget {
  const _DemoStatusPill({required this.status, required this.color});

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
          context.tr(status),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}

class _DemoAnalyticsResultCard extends StatelessWidget {
  const _DemoAnalyticsResultCard({
    required this.result,
    required this.isPastExam,
    required this.onReview,
    required this.onStudyPlan,
  });

  final DemoQuizResult result;
  final bool isPastExam;
  final VoidCallback onReview;
  final VoidCallback? onStudyPlan;

  @override
  Widget build(BuildContext context) {
    final color = _demoAnalyticsColor(result.percentage, 1);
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
                Text(context.localizedSubject(result.subject),
                    style: Theme.of(context).textTheme.titleMedium),
                Chip(
                  label: Text(context.tr(isPastExam ? 'Past Exam' : 'Quiz')),
                  visualDensity: VisualDensity.compact,
                ),
                _DemoStatusPill(
                  status:
                      context.tr(_demoAnalyticsStatus(result.percentage, 1)),
                  color: color,
                ),
              ],
            ),
            Text(
              _localizedDemoResultTitle(
                context,
                context.watch<DemoProvider?>(),
                result,
                fallback: context.tr('Practice assessment'),
              ),
            ),
            Text(
              '${result.score}/${result.total} • ${result.percentage}% • '
              '${result.completedAt.month}/${result.completedAt.day}/${result.completedAt.year}',
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: onReview,
                  icon: const Icon(Icons.rate_review_outlined, size: 18),
                  label: Text(context.tr('Review & Explain')),
                ),
                if (onStudyPlan != null)
                  FilledButton.tonalIcon(
                    onPressed: onStudyPlan,
                    icon: const Icon(Icons.event_note_outlined, size: 18),
                    label: Text(context.tr('Study Plan')),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

String _demoAnalyticsStatus(num score, int attempts) => attempts == 0
    ? 'Not Started'
    : score >= 80
        ? 'Excellent'
        : score >= 50
            ? 'Good'
            : 'At-Risk';

Color _demoAnalyticsColor(num score, int attempts) => attempts == 0
    ? const Color(0xFF98A2B3)
    : score >= 80
        ? const Color(0xFF15803D)
        : score >= 50
            ? const Color(0xFFD97706)
            : const Color(0xFFDC2626);

double _demoMean(List<DemoQuizResult> results) {
  if (results.isEmpty) return 0;
  return results.map((item) => item.percentage).reduce((a, b) => a + b) /
      results.length;
}

class _MasteryBar extends StatelessWidget {
  const _MasteryBar({
    required this.subject,
    required this.value,
    required this.started,
    required this.threshold,
  });

  final String subject;
  final int value;
  final bool started;
  final int threshold;

  @override
  Widget build(BuildContext context) {
    final color = !started
        ? Theme.of(context).colorScheme.outline
        : value < threshold
            ? Theme.of(context).colorScheme.error
            : value < 80
                ? const Color(0xFFD97706)
                : const Color(0xFF16803C);
    final status = !started
        ? context.tr('Not Started')
        : value < threshold
            ? context.tr('At-Risk')
            : value < 80
                ? context.tr('Good')
                : context.tr('Excellent');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(child: Text(context.localizedSubject(subject))),
              Text(
                '${started ? value : 0}% • $status',
                style: TextStyle(color: color, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 3),
          LinearProgressIndicator(
            value: started ? value / 100 : 0,
            minHeight: 8,
            color: color,
          ),
        ],
      ),
    );
  }
}

class _MaterialCard extends StatelessWidget {
  const _MaterialCard({required this.material});

  final DemoMaterial material;

  @override
  Widget build(BuildContext context) => Card(
        child: ExpansionTile(
          leading: Icon(material.kind.toLowerCase().contains('youtube')
              ? Icons.play_circle_outline
              : Icons.picture_as_pdf_outlined),
          title:
              Text(context.localizedContent(material.title, material.titleAm)),
          subtitle: Text(
            '${context.localizedContent(material.chapter, material.chapterAm)} • ${context.tr(material.kind)}',
          ),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (material.hasFile || material.sourceType == 'link')
                    FilledButton.icon(
                      onPressed: () async {
                        final opened = await _openDemoMaterial(material);
                        if (!opened && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                context.tr(
                                    'Could not open or download the material file.'),
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.picture_as_pdf_outlined),
                      label: Text(
                          material.fileName ?? context.tr('Open material')),
                    )
                  else if (material.content.isNotEmpty)
                    SelectableText(
                      context.localizedContent(
                          material.content, material.contentAm),
                    ),
                  if (_isDemoVideoMaterial(material))
                    TextButton.icon(
                      onPressed: () => _showDemoVideoPlayer(context, material),
                      icon: const Icon(Icons.play_arrow),
                      label: Text(context.tr('Watch video')),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
}

Future<void> _openDemoStudentBookReader({
  required BuildContext context,
  required DemoProvider repository,
  required String username,
  required DemoMaterial material,
  required bool offlineMode,
}) async {
  final initial = _learningMaterialFromDemo(
    context,
    material,
    repository.materialProgressFor(username, material.id),
  );
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => StudentBookReaderScreen(
        initialMaterial: initial,
        loadBook: (id) async {
          if (offlineMode && !repository.isMaterialOfflineFor(username, id)) {
            throw StateError(
              'Offline - Connect to Internet to Read this uncached book.',
            );
          }
          final book = repository.materials
              .where((candidate) => candidate.id == id)
              .firstOrNull;
          if (book == null || !book.isPublished) {
            throw StateError('This published book is no longer available.');
          }
          return _learningMaterialFromDemo(
            context,
            book,
            repository.materialProgressFor(username, id),
          );
        },
        isOffline: (id) async => repository.isMaterialOfflineFor(username, id),
        saveOffline: (book) async =>
            repository.saveMaterialOfflineFor(username, book.id),
        removeOffline: (id) async =>
            repository.removeMaterialOfflineFor(username, id),
        saveProgress: (id, index, percent) async =>
            repository.updateMaterialProgressFor(
          username: username,
          materialId: id,
          lastChapterIndex: index,
          progressPercent: percent,
        ),
        offlineMode: offlineMode,
        openFileUrl: openExternalUrl,
        openAttachment: (book) async {
          final source = repository.materials
              .where((candidate) => candidate.id == book.id)
              .firstOrNull;
          if (source == null) return false;
          return _openDemoMaterial(source);
        },
      ),
    ),
  );
}

class _DemoStudentBookCard extends StatefulWidget {
  const _DemoStudentBookCard({
    required this.material,
    required this.repository,
    required this.username,
    required this.offlineMode,
  });

  final DemoMaterial material;
  final DemoProvider repository;
  final String username;
  final bool offlineMode;

  @override
  State<_DemoStudentBookCard> createState() => _DemoStudentBookCardState();
}

class _DemoStudentBookCardState extends State<_DemoStudentBookCard> {
  late bool _savedOffline = widget.repository.isMaterialOfflineFor(
    widget.username,
    widget.material.id,
  );
  bool _downloading = false;

  Future<void> _toggleOffline() async {
    try {
      if (widget.offlineMode && !_savedOffline) {
        throw StateError('Offline - Connect to Internet to Save this book.');
      }
      if (_savedOffline) {
        widget.repository.removeMaterialOfflineFor(
          widget.username,
          widget.material.id,
        );
      } else {
        widget.repository.saveMaterialOfflineFor(
          widget.username,
          widget.material.id,
        );
      }
      if (mounted) setState(() => _savedOffline = !_savedOffline);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  Future<void> _openReader() async {
    await _openDemoStudentBookReader(
      context: context,
      repository: widget.repository,
      username: widget.username,
      material: widget.material,
      offlineMode: widget.offlineMode,
    );
    if (mounted) {
      setState(() {
        _savedOffline = widget.repository.isMaterialOfflineFor(
          widget.username,
          widget.material.id,
        );
      });
    }
  }

  Future<void> _downloadBook() async {
    try {
      final material = widget.material;
      final extension =
          material.fileFormat?.toLowerCase() == 'docx' ? 'docx' : 'pdf';
      final fileName = material.fileName?.trim().isNotEmpty == true
          ? material.fileName!.trim()
          : '${material.title.replaceAll(RegExp(r'[<>:"/\\\\|?*]'), '_')}.$extension';
      List<int> bytes;
      if (material.fileStorageKey != null) {
        final stored = await readDemoBookFile(material.fileStorageKey!);
        if (stored == null) {
          throw StateError('The uploaded file is no longer available.');
        }
        bytes = stored;
      } else if (material.fileDataBase64 != null) {
        bytes = base64Decode(material.fileDataBase64!);
      } else {
        bytes = createStructuredBookPdf(
          _learningMaterialFromDemo(
            context,
            material,
            widget.repository.materialProgressFor(
              widget.username,
              material.id,
            ),
          ),
        );
      }
      final location = await saveDownloadedBytes(
        fileName: fileName,
        bytes: bytes,
        contentType: material.fileFormat == 'docx'
            ? 'application/vnd.openxmlformats-officedocument.wordprocessingml.document'
            : 'application/pdf',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(location == 'browser-download'
              ? '${context.tr('Download started')}: $fileName'
              : '${context.tr('Downloaded to')} ${location ?? fileName}'),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text('${context.tr('Could not download this book')}: $error'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final material = widget.material;
    final progress =
        widget.repository.materialProgressFor(widget.username, material.id);
    final percent = progress?.progressPercent ?? 0;
    final format = material.fileFormat ??
        (_demoBookType(material) == 'pdf_note' ? 'pdf' : 'text');
    final badge = format == 'pdf'
        ? 'PDF'
        : format == 'docx'
            ? 'DOCX'
            : _demoBookType(material) == 'textbook'
                ? 'TEXTBOOK'
                : 'TEXT';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: ValueKey('demo-student-book-${material.id}'),
        onTap: _openReader,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    child: Icon(badge == 'PDF'
                        ? Icons.picture_as_pdf_outlined
                        : Icons.menu_book_outlined),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.localizedContent(
                              material.title, material.titleAm),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${context.localizedContent(material.chapter, material.chapterAm)} • ${material.authorOrSource ?? context.tr(material.kind)}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(badge),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Text(context.tr(material.fileSizeLabel ??
                      (material.hasFile
                          ? 'Available offline'
                          : 'Available in app'))),
                  if (_savedOffline)
                    Chip(
                      visualDensity: VisualDensity.compact,
                      avatar: Icon(Icons.offline_pin, size: 16),
                      label: Text(context.tr('Saved Offline')),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: percent.clamp(0, 100) / 100),
              const SizedBox(height: 4),
              Text('${percent.toStringAsFixed(0)}% ${context.tr('read')}'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: _openReader,
                    icon: const Icon(Icons.menu_book_outlined),
                    label: Text(
                        context.tr(percent > 0 ? 'Continue' : 'Open / Read')),
                  ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: _toggleOffline,
                    icon: Icon(_savedOffline
                        ? Icons.delete_outline
                        : Icons.download_outlined),
                    label: Text(
                      context.tr(
                          _savedOffline ? 'Remove Offline' : 'Save Offline'),
                    ),
                  ),
                  OutlinedButton.icon(
                    key: ValueKey('demo-student-book-download-${material.id}'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                    ),
                    onPressed: _downloading
                        ? null
                        : () async {
                            setState(() => _downloading = true);
                            try {
                              await _downloadBook();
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

class _DemoVideoCard extends StatelessWidget {
  const _DemoVideoCard({
    required this.material,
    required this.offlineMode,
  });

  final DemoMaterial material;
  final bool offlineMode;

  @override
  Widget build(BuildContext context) => Card(
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (material.thumbnailUrl != null)
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
                child: Image.network(
                  material.thumbnailUrl!,
                  height: 190,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const SizedBox(
                    height: 120,
                    child: Center(child: Icon(Icons.play_circle_outline)),
                  ),
                ),
              ),
            ListTile(
              title: Text(
                context.localizedContent(material.title, material.titleAm),
                style: const TextStyle(
                  color: Color(0xFF172033),
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                '${context.localizedSubject(material.subject)} • ${context.tr(material.grade)} • ${context.localizedContent(material.chapter, material.chapterAm)}'
                '${material.durationSeconds == null ? '' : ' • ${material.durationSeconds} ${context.tr('seconds')}'}'
                '${material.description?.isNotEmpty == true ? '\n${context.localizedContent(material.description!, material.descriptionAm)}' : ''}',
              ),
              trailing: IconButton(
                tooltip: context.tr('Watch video'),
                onPressed: () {
                  if (offlineMode) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          context.tr(
                            'Internet Connection Required for Video Streaming.',
                          ),
                        ),
                      ),
                    );
                    return;
                  }
                  showYoutubeVideoPlayer(
                    context,
                    videoUrl: material.content,
                    title: material.title,
                  );
                },
                icon: const Icon(Icons.play_circle_fill),
              ),
            ),
          ],
        ),
      );
}

class _StudyPlanCard extends StatelessWidget {
  const _StudyPlanCard({
    required this.plan,
    this.readOnly = false,
    this.offlineMode = false,
    this.onOpenBook,
    this.onReviewResult,
    this.onRetakeQuiz,
  });

  final DemoStudyPlan? plan;
  final bool readOnly;
  final bool offlineMode;
  final Future<void> Function(DemoMaterial material)? onOpenBook;
  final Future<void> Function(DemoQuizResult result)? onReviewResult;
  final Future<void> Function(DemoQuiz quiz)? onRetakeQuiz;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DemoProvider?>();
    final chapters = plan?.weakChapters.toSet() ?? const <String>{};
    final chapterResources = plan == null || provider == null
        ? const <DemoMaterial>[]
        : provider.materials.where((item) =>
            canonicalSaamepSubject(item.subject) ==
                canonicalSaamepSubject(plan!.subject) &&
            _demoGrade(item.grade) == 'Grade 8' &&
            chapters.contains(item.chapter));
    final attachedResources = plan == null || provider == null
        ? const <DemoMaterial>[]
        : provider.materials.where((item) =>
            plan!.resourceIds.contains(item.id) ||
            plan!.videoIds.contains(item.id));
    final resources =
        (attachedResources.isNotEmpty ? attachedResources : chapterResources)
            .toList(growable: false);
    final books = resources
        .where(
            (item) => !_isDemoVideoMaterial(item) && item.kind != 'Past Exam')
        .toList(growable: false);
    final videos =
        resources.where(_isDemoVideoMaterial).toList(growable: false);
    final chapterQuizzes = plan == null || provider == null
        ? const <DemoQuiz>[]
        : [...provider.quizzes, ...provider.pastExams].where((quiz) =>
            canonicalSaamepSubject(quiz.subject) ==
                canonicalSaamepSubject(plan!.subject) &&
            _demoGrade(quiz.grade) == 'Grade 8' &&
            chapters.contains(quiz.chapter));
    final attachedQuizzes = plan == null || provider == null
        ? const <DemoQuiz>[]
        : [...provider.quizzes, ...provider.pastExams]
            .where((quiz) => plan!.quizIds.contains(quiz.id));
    final quizzes =
        (attachedQuizzes.isNotEmpty ? attachedQuizzes : chapterQuizzes)
            .toList(growable: false);
    final results = <DemoQuizResult>[];
    if (plan != null && provider != null) {
      results.addAll(
        provider.resultsFor(plan!.username).where((result) =>
            canonicalSaamepSubject(result.subject) ==
            canonicalSaamepSubject(plan!.subject)),
      );
      results.sort(
        (left, right) => right.completedAt.compareTo(left.completedAt),
      );
    }
    final reviewResult = plan == null
        ? null
        : results
                .where((result) =>
                    result.weakChapters.any(chapters.contains) ||
                    (result.quizId != null &&
                        plan!.quizIds.contains(result.quizId)))
                .firstOrNull ??
            results.firstOrNull;
    final progress = plan == null || plan!.durationDays == 0
        ? 0.0
        : (plan!.completedDayCount / plan!.durationDays)
            .clamp(0.0, 1.0)
            .toDouble();
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: plan == null
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(context.tr('Adaptive Study Plan'),
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 6),
                  Text(
                    context.tr(
                        'Your low score has been recorded. Review weak chapters and retry the practice quiz.'),
                  ),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.localizedContent(
                      plan!.title ??
                          '${plan!.durationDays}-${context.tr('day')} ${context.localizedSubject(plan!.subject)} ${context.tr('study plan')}',
                      plan!.titleAm,
                    ),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Chip(
                        label: Text(plan!.assignedByTeacher
                            ? context.tr('Assigned by Teacher')
                            : context.tr('Auto-Generated (<50%)')),
                        visualDensity: VisualDensity.compact,
                      ),
                      if (plan!.triggerScore != null)
                        Chip(
                          label: Text(
                            '${context.tr('Triggered by')} ${plan!.triggerScore}% ${context.tr('in')} '
                            '${context.localizedContent(plan!.triggerAssessment ?? plan!.subject, plan!.triggerAssessmentAm)}',
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      Chip(
                        label: Text(
                          plan!.completedDayCount >= plan!.durationDays
                              ? context.tr('Completed ✓')
                              : context.tr('Active'),
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  Text(
                    '${context.tr('Weak chapter(s)')}: ${plan!.weakTopic != null ? context.localizedContent(plan!.weakTopic!, plan!.weakTopicAm) : plan!.weakChapters.asMap().entries.map((entry) => context.localizedContent(entry.value, plan!.weakChaptersAm.length > entry.key ? plan!.weakChaptersAm[entry.key] : null)).join(', ')}',
                  ),
                  if (plan!.guidance.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      '${context.tr('Teacher guidance')}: ${context.localizedContent(plan!.guidance, plan!.guidanceAm)}',
                    ),
                  ],
                  const SizedBox(height: 8),
                  Text(
                    '${plan!.completedDayCount} / ${plan!.durationDays} ${context.tr('days')} • '
                    '${(progress * 100).round()}%',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(value: progress),
                  const SizedBox(height: 8),
                  for (var index = 0; index < plan!.durationDays; index++)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CheckboxListTile(
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              value: plan!.completedDays.contains(index + 1),
                              onChanged: readOnly || provider == null
                                  ? null
                                  : (completed) =>
                                      provider.setStudyPlanDayCompleted(
                                        id: plan!.id,
                                        day: index + 1,
                                        completed: completed == true,
                                      ),
                              title: Text(
                                '${context.tr('Day')} ${index + 1} • '
                                '${context.localizedContent(_chapterAt(plan!, index), plan!.weakChaptersAm.isNotEmpty ? plan!.weakChaptersAm[index % plan!.weakChaptersAm.length] : null)}',
                              ),
                              subtitle: Text(
                                context.localizedContent(
                                  plan!.dailyTasks[index],
                                  index < plan!.dailyTasksAm.length
                                      ? plan!.dailyTasksAm[index]
                                      : null,
                                ),
                              ),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.only(left: 12, bottom: 8),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                children: [
                                  if (_isBookDay(plan!, index) &&
                                      books.isNotEmpty &&
                                      onOpenBook != null)
                                    OutlinedButton.icon(
                                      onPressed: () => onOpenBook!(books.first),
                                      icon: const Icon(Icons.menu_book_outlined,
                                          size: 18),
                                      label: Text(context.tr('Open Book')),
                                    ),
                                  if (_isVideoDay(plan!, index) &&
                                      videos.isNotEmpty)
                                    OutlinedButton.icon(
                                      onPressed: offlineMode
                                          ? () => ScaffoldMessenger.of(context)
                                                  .showSnackBar(SnackBar(
                                                content: Text(context.tr(
                                                  'Internet Connection Required for Video Streaming.',
                                                )),
                                              ))
                                          : () => _showDemoVideoPlayer(
                                              context, videos.first),
                                      icon: const Icon(
                                          Icons.play_circle_outline,
                                          size: 18),
                                      label: Text(context.tr('Watch Video')),
                                    ),
                                  if (_isReviewDay(plan!, index) &&
                                      reviewResult != null &&
                                      onReviewResult != null)
                                    OutlinedButton.icon(
                                      onPressed: () =>
                                          onReviewResult!(reviewResult),
                                      icon: const Icon(
                                          Icons.rate_review_outlined,
                                          size: 18),
                                      label:
                                          Text(context.tr('Review & Explain')),
                                    ),
                                  if (index + 1 == plan!.durationDays &&
                                      quizzes.isNotEmpty &&
                                      onRetakeQuiz != null)
                                    FilledButton.tonalIcon(
                                      onPressed: () =>
                                          onRetakeQuiz!(quizzes.first),
                                      icon: const Icon(Icons.replay_outlined,
                                          size: 18),
                                      label: Text(
                                        quizzes.first.examType == 'PAST_EXAM'
                                            ? context.tr('Retake Past Exam')
                                            : context.tr('Retake Quiz'),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  bool _isBookDay(DemoStudyPlan plan, int index) =>
      plan.durationDays == 3 ? index == 0 : index < 2;

  bool _isVideoDay(DemoStudyPlan plan, int index) =>
      plan.durationDays == 3 ? index == 1 : index == 2 || index == 3;

  bool _isReviewDay(DemoStudyPlan plan, int index) =>
      plan.durationDays == 3 ? index == 2 : index == 4 || index == 5;

  String _chapterAt(DemoStudyPlan plan, int index) => plan.weakChapters.isEmpty
      ? plan.subject
      : plan.weakChapters[index % plan.weakChapters.length];
}

class _PlanResourceButton extends StatelessWidget {
  const _PlanResourceButton({required this.material});

  final DemoMaterial material;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () async {
            if (_isDemoVideoMaterial(material)) {
              await _showDemoVideoPlayer(context, material);
              return;
            }
            final opened = material.hasFile || material.sourceType == 'link'
                ? await _openDemoMaterial(material)
                : await openExternalUrl(material.content);
            if (!opened && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content:
                      Text(context.tr('Could not open the assigned resource.')),
                ),
              );
            }
          },
          icon: Icon(!material.hasFile && material.sourceType != 'link'
              ? Icons.play_circle_outline
              : Icons.picture_as_pdf_outlined),
          label: Text(
            context.localizedContent(material.title, material.titleAm),
          ),
        ),
      );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 155,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value, style: Theme.of(context).textTheme.headlineSmall),
                Text(label),
              ],
            ),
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
          padding: const EdgeInsets.all(16),
          child: Text(
            message,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
      );
}

T? _lastOrNull<T>(List<T> items) => items.isEmpty ? null : items.last;
