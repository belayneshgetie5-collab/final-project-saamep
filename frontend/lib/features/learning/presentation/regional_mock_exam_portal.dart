import 'package:flutter/material.dart';

import '../../../core/learning/grade8_subjects.dart';
import '../../../core/localization/app_localizations.dart';
import '../../auth/domain/entities/auth_user_entity.dart';
import '../domain/learning_entities.dart';

typedef StudentExamUnlock = Future<StudentExamSession> Function(
  StudentExamPaper paper, {
  String? pin,
  required bool ethicsCertified,
});

typedef StudentExamLaunch = Future<void> Function(
  StudentExamPaper paper,
  StudentExamSession session,
);

class RegionalMockExamPortal extends StatefulWidget {
  const RegionalMockExamPortal({
    super.key,
    required this.student,
    required this.schoolStudentId,
    required this.gradeSection,
    required this.papers,
    required this.demoMode,
    required this.onUnlock,
    required this.onStartExam,
    this.initialTab = 0,
  });

  final AuthUserEntity student;
  final String schoolStudentId;
  final String gradeSection;
  final List<StudentExamPaper> papers;
  final bool demoMode;
  final StudentExamUnlock onUnlock;
  final StudentExamLaunch onStartExam;
  final int initialTab;

  @override
  State<RegionalMockExamPortal> createState() => _RegionalMockExamPortalState();
}

class _RegionalMockExamPortalState extends State<RegionalMockExamPortal>
    with SingleTickerProviderStateMixin {
  static const _years = [
    '2015 E.C.',
    '2016 E.C.',
    '2017 E.C.',
    '2018 E.C.',
    '2019 E.C.',
  ];
  static const _subjects = [
    'Mathematics',
    'English',
    'General Science',
    'ሕብረተሰብ',
    'Citizenship',
    'አማርኛ',
  ];
  static const _codes = {
    'Mathematics': 'MATH-08',
    'English': 'ENG-08',
    'General Science': 'SCI-08',
    'ሕብረተሰብ': 'SOC-08',
    'Citizenship': 'CIV-08',
    'አማርኛ': 'AMH-08',
  };
  static const _minutes = {
    'Mathematics': 90,
    'English': 60,
    'General Science': 60,
    'ሕብረተሰብ': 60,
    'Citizenship': 50,
    'አማርኛ': 60,
  };

  late final TabController _tabs;
  String _year = '2018 E.C.';

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, 1).toInt(),
    );
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  String get _selectedYear => _years.contains(_year) ? _year : _years.first;

  List<StudentExamPaper> _papers(String mode) => widget.papers
      .where((paper) =>
          paper.examMode.trim().toLowerCase() == mode &&
          _normalizeYear(paper.examYear) == _selectedYear)
      .toList(growable: false);

  StudentExamPaper? _subjectPaper(String mode, String subject) {
    for (final paper in _papers(mode)) {
      if (!paper.isComprehensive &&
          canonicalSaamepSubject(paper.subject) ==
              canonicalSaamepSubject(subject)) {
        return paper;
      }
    }
    return null;
  }

  String _normalizeYear(String value) =>
      value.trim().replaceAll('ዓ.ም.', 'E.C.').replaceAll(RegExp(r'\s+'), ' ');

  double _availableWidth(BuildContext context, BoxConstraints constraints) {
    if (constraints.maxWidth.isFinite) return constraints.maxWidth;
    final screenWidth = MediaQuery.sizeOf(context).width;
    return screenWidth.isFinite ? screenWidth : 1120;
  }

  double _portalContentWidth(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    if (!screenWidth.isFinite) return 1120;
    return screenWidth.clamp(0.0, 1120.0).toDouble();
  }

  Future<void> _startMock(StudentExamPaper paper) async {
    try {
      final session = await widget.onUnlock(
        paper,
        ethicsCertified: false,
      );
      if (!mounted) return;
      await widget.onStartExam(paper, session);
    } catch (error) {
      if (mounted) _showMessage(_errorText(error));
    }
  }

  Future<void> _openGateway(StudentExamPaper paper) async {
    var pin = '';
    var ethicsCertified = false;
    var submitting = false;
    String? error;
    final code = _codes[paper.subject]?.split('-').first ?? 'EXAM';
    final examYear = RegExp(r'\d{4}').firstMatch(paper.examYear)?.group(0) ??
        _selectedYear.substring(0, 4);
    final expectedDemoPin = '$code-$examYear';
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFF073B42),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          context.tr('Ministry Examination Security Gateway'),
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: 7),
                        Text(
                          context.tr(
                            'Center: 04-2016-MA • Mekdela Amba Community School',
                          ),
                          style: TextStyle(color: Color(0xFFD4E5E5)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _gatewayCandidateCard(),
                  const SizedBox(height: 12),
                  _targetPaperCard(paper),
                  const SizedBox(height: 14),
                  TextField(
                    key: const ValueKey('regional-exam-pin-field'),
                    onChanged: (value) => pin = value,
                    decoration: InputDecoration(
                      labelText: context.tr('Invigilator Room Session PIN'),
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),
                      suffixIcon: widget.demoMode
                          ? Tooltip(
                              message:
                                  '${context.tr('Demo PIN')}: $expectedDemoPin',
                              child: Padding(
                                padding: EdgeInsets.all(8),
                                child: Chip(
                                  label: Text(context.tr('Demo PIN')),
                                  visualDensity: VisualDensity.compact,
                                ),
                              ),
                            )
                          : null,
                    ),
                  ),
                  if (widget.demoMode) ...[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        key: const ValueKey('regional-demo-pin'),
                        label: Text(
                          '${context.tr('Demo PIN')}: $expectedDemoPin',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  CheckboxListTile(
                    key: const ValueKey('regional-exam-ethics'),
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: ethicsCertified,
                    onChanged: submitting
                        ? null
                        : (value) => setDialogState(
                              () => ethicsCertified = value ?? false,
                            ),
                    title: Text(
                      context.tr(
                        'I certify that I will follow examination rules and will not use unauthorized assistance.',
                      ),
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      key: const ValueKey('regional-exam-gateway-error'),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEE2E2),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        error!,
                        style: const TextStyle(color: Color(0xFF991B1B)),
                      ),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      TextButton(
                        onPressed: submitting
                            ? null
                            : () => Navigator.pop(dialogContext),
                        child: Text(context.tr('Cancel')),
                      ),
                      FilledButton.icon(
                        key: const ValueKey('regional-exam-unlock'),
                        onPressed: submitting
                            ? null
                            : () async {
                                if (pin.trim().isEmpty) {
                                  setDialogState(() => error = context.tr(
                                      'Enter the invigilator session PIN.'));
                                  return;
                                }
                                if (!ethicsCertified) {
                                  setDialogState(() => error = context.tr(
                                      'Confirm the examination ethics certification.'));
                                  return;
                                }
                                setDialogState(() {
                                  submitting = true;
                                  error = null;
                                });
                                try {
                                  final session = await widget.onUnlock(
                                    paper,
                                    pin: pin.trim(),
                                    ethicsCertified: true,
                                  );
                                  if (!dialogContext.mounted) return;
                                  Navigator.pop(dialogContext);
                                  await widget.onStartExam(paper, session);
                                } catch (exception) {
                                  if (!dialogContext.mounted) return;
                                  setDialogState(() {
                                    submitting = false;
                                    error = _errorText(exception);
                                  });
                                }
                              },
                        icon: submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.lock_open),
                        label: Text(
                          '${context.tr('Unlock & Start Examination')} →',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _gatewayCandidateCard() => Card(
        color: const Color(0xFFF0F7F5),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.student.fullName,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                  Chip(
                    avatar: Icon(Icons.verified, color: Color(0xFF15803D)),
                    label: Text(context.tr('VERIFIED')),
                    backgroundColor: Color(0xFFDCFCE7),
                  ),
                ],
              ),
              Text(
                '${context.tr('Roll No')}: ${widget.schoolStudentId}',
              ),
              Text(
                '${context.tr('Exam Desk')}: ${widget.gradeSection} • '
                '${context.tr('Room')} 04',
              ),
            ],
          ),
        ),
      );

  Widget _targetPaperCard(StudentExamPaper paper) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('TARGET EXAMINATION PAPER'),
                style: TextStyle(
                  color: Color(0xFF53636B),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      context.localizedContent(
                        paper.title,
                        paper.titleAm ??
                            '${context.localizedSubject(paper.subject)} '
                                '${context.tr('Grade 8 Regional Examination')}',
                      ),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Chip(
                    label: Text(_codes[paper.subject] ?? 'ALL-08'),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              Text(
                '${paper.questionCount} ${context.tr('questions')} • '
                '${paper.durationMinutes} ${context.tr('minutes')} • '
                '${context.localizedExamYear(paper.examYear)}',
              ),
            ],
          ),
        ),
      );

  String _errorText(Object error) {
    final text = error.toString().replaceFirst('Exception: ', '').trim();
    if (text.isEmpty || text == 'null') {
      return context.tr(
        'The exam could not be unlocked. Check the PIN and try again.',
      );
    }
    return context.tr(text);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          backgroundColor: const Color(0xFFF4F7F8),
          body: SafeArea(
            child: Column(
              children: [
                _portalHeader(),
                Material(
                  color: Colors.white,
                  child: TabBar(
                    controller: _tabs,
                    tabs: [
                      Tab(
                        key: const ValueKey('exam-portal-tab-mock'),
                        icon: const Icon(Icons.schedule),
                        text: context.tr('Mock Exam'),
                      ),
                      Tab(
                        key: const ValueKey('exam-portal-tab-regional'),
                        icon: const Icon(Icons.workspace_premium_outlined),
                        text: context.tr('Regional Exam'),
                      ),
                    ],
                    labelColor: const Color(0xFF075985),
                    unselectedLabelColor: const Color(0xFF64748B),
                    indicatorColor: const Color(0xFF0F766E),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    controller: _tabs,
                    children: [
                      _mockExamTab(),
                      _regionalExamTab(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _portalHeader() => Material(
        color: Colors.white,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1120),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 16, 12),
              child: Column(
                children: [
                  Row(
                    children: [
                      TextButton.icon(
                        key: const ValueKey('exam-portal-back'),
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back),
                        label: Text(context.tr('Back to Subjects')),
                      ),
                      const Spacer(),
                      Flexible(
                        child: Chip(
                          avatar: const Icon(Icons.verified_user_outlined),
                          label: Text(
                            '${widget.student.fullName} • ID ${widget.schoolStudentId}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      context.tr(
                        'Mekdela Amba Community School • Grade 8 Regional Exam',
                      ),
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  Widget _yearSelector() => DropdownButtonFormField<String>(
        key: ValueKey('exam-portal-year-$_year'),
        isExpanded: true,
        initialValue: _selectedYear,
        decoration: InputDecoration(
          labelText: context.tr('Academic Year'),
          border: OutlineInputBorder(),
          prefixIcon: Icon(Icons.event_outlined),
        ),
        items: [
          for (final year in _years)
            DropdownMenuItem(
              value: year,
              child: Text(context.localizedExamYear(year)),
            ),
        ],
        onChanged: (year) {
          if (year != null) setState(() => _year = year);
        },
      );

  Widget _mockExamTab() {
    final papers = _papers('mock_exam');
    final comprehensive =
        papers.where((item) => item.isComprehensive).firstOrNull;
    return Center(
      child: SizedBox(
        width: _portalContentWidth(context),
        child: ListView(
          key: const ValueKey('mock-exam-list'),
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              context.tr(
                'MEKDELA AMBA UNIVERSITY COMMUNITY SCHOOL • GRADE 8 REGIONAL EXAM',
              ),
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: const Color(0xFF0F766E),
                    fontWeight: FontWeight.w800,
                    letterSpacing: .5,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              context.tr('Official Regional Ministry Timed Mock Exams'),
              style: Theme.of(context)
                  .textTheme
                  .headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            _yearSelector(),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = _availableWidth(context, constraints);
                final columns = availableWidth >= 900
                    ? 4
                    : availableWidth >= 520
                        ? 2
                        : 1;
                const gap = 10.0;
                final width = ((availableWidth - gap * (columns - 1)) / columns)
                    .clamp(0.0, availableWidth)
                    .toDouble();
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    _kpi(
                      width,
                      context.tr('Available Exams'),
                      context.tr('7 Full Papers'),
                      context.tr('6 Subjects + 1 Comprehensive'),
                      Icons.assignment_outlined,
                    ),
                    _kpi(
                      width,
                      context.tr('Official Timings'),
                      context.tr('50 - 90 Mins'),
                      context.tr('Subject-calibrated countdown'),
                      Icons.timer_outlined,
                    ),
                    _kpi(
                      width,
                      context.tr('Passing Threshold'),
                      context.tr('50% Minimum'),
                      context.tr('< 50% triggers Study Plan'),
                      Icons.flag_outlined,
                    ),
                    _kpi(
                      width,
                      context.tr('Exam Navigation'),
                      context.tr('Grid Palette'),
                      context.tr('1-N quick jump bottom sheet'),
                      Icons.grid_view_rounded,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 18),
            _comprehensiveCard(comprehensive),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = _availableWidth(context, constraints);
                final columns = availableWidth >= 920
                    ? 3
                    : availableWidth >= 580
                        ? 2
                        : 1;
                const gap = 14.0;
                final width = ((availableWidth - gap * (columns - 1)) / columns)
                    .clamp(0.0, availableWidth)
                    .toDouble();
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final subject in _subjects)
                      SizedBox(
                        width: width,
                        child: _mockSubjectCard(
                          subject,
                          _subjectPaper('mock_exam', subject),
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _kpi(
    double width,
    String title,
    String value,
    String detail,
    IconData icon,
  ) =>
      SizedBox(
        width: width,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFFE0F2FE),
                  foregroundColor: const Color(0xFF075985),
                  child: Icon(icon),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(title),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      Text(
                        context.tr(value),
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(context.tr(detail),
                          style: Theme.of(context).textTheme.bodySmall),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  Widget _comprehensiveCard(StudentExamPaper? paper) => Card(
        color: const Color(0xFFE8F4F2),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.tr('ALL-SUBJECT COMPREHENSIVE MODEL EXAM'),
                style: TextStyle(
                  color: Color(0xFF0F766E),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .7,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                context.tr('All-Subject Comprehensive Model Exam'),
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${paper?.questionCount ?? 60} ${context.tr('MCQs')} • '
                '90 ${context.tr('minutes')} • '
                '${context.localizedExamYear(_year)}',
              ),
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  key: const ValueKey('comprehensive-exam-start'),
                  onPressed: paper == null ? null : () => _startMock(paper),
                  icon: const Icon(Icons.play_arrow),
                  label: Text('${context.tr('Start Exam')} →'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _mockSubjectCard(String subject, StudentExamPaper? paper) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _codes[subject]!,
                      style: const TextStyle(
                        color: Color(0xFF0F766E),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(Icons.timer_outlined, size: 18),
                  const SizedBox(width: 4),
                  Text(
                    '${_minutes[subject]} ${context.tr('Mins')}',
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                subject == 'English'
                    ? context.tr('English Language')
                    : subject == 'Citizenship'
                        ? context.tr('Citizenship Education')
                        : context.localizedSubject(subject),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${paper?.questionCount ?? 0} ${context.tr('questions')} • '
                '${context.localizedExamYear(_year)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: ValueKey('mock-start-${_codes[subject]}'),
                  onPressed: paper == null ? null : () => _startMock(paper),
                  child: Text('${context.tr('Start Exam')} →'),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _regionalExamTab() {
    final papers = _papers('regional_exam');
    return Center(
      child: SizedBox(
        width: _portalContentWidth(context),
        child: ListView(
          key: const ValueKey('regional-exam-list'),
          padding: const EdgeInsets.all(20),
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF073B42),
                borderRadius: BorderRadius.circular(18),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availableWidth = _availableWidth(context, constraints);
                  final heading = Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.tr(
                          'MINISTRY OF EDUCATION • SOUTH WOLLO EXAMINATION BOARD',
                        ),
                        style: TextStyle(
                          color: Color(0xFFB7D9D5),
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .8,
                        ),
                      ),
                      SizedBox(height: 9),
                      Text(
                        context.tr(
                          'Grade 8 Official Regional Ministry Examination',
                        ),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  );
                  if (availableWidth < 520) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        const SizedBox(height: 14),
                        _yearSelector()
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: heading),
                      const SizedBox(width: 16),
                      SizedBox(width: 220, child: _yearSelector()),
                    ],
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
            _candidatePass(),
            const SizedBox(height: 20),
            Text(
              '${context.tr('Official Ministry Exam Papers')} '
              '(${context.localizedExamYear(_year)})',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            LayoutBuilder(
              builder: (context, constraints) {
                final availableWidth = _availableWidth(context, constraints);
                final columns = availableWidth >= 900
                    ? 3
                    : availableWidth >= 580
                        ? 2
                        : 1;
                const gap = 14.0;
                final width = ((availableWidth - gap * (columns - 1)) / columns)
                    .clamp(0.0, availableWidth)
                    .toDouble();
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final subject in _subjects)
                      SizedBox(
                        width: width,
                        child: _regionalSubjectCard(
                          subject,
                          _subjectPaper('regional_exam', subject),
                        ),
                      ),
                  ],
                );
              },
            ),
            if (papers.isEmpty)
              Padding(
                padding: EdgeInsets.only(top: 16),
                child: Text(
                  context.tr(
                    'No Regional Exam papers are published for this year.',
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _candidatePass() => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final availableWidth = _availableWidth(context, constraints);
                  final heading = Row(
                    children: [
                      const Icon(
                        Icons.badge_outlined,
                        color: Color(0xFF0F766E),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          context.tr('Official Candidate Examination Pass'),
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  );
                  final verified = Chip(
                    avatar: Icon(Icons.verified, color: Color(0xFF15803D)),
                    label: Text('${context.tr('Verified Candidate')} ✓'),
                    backgroundColor: Color(0xFFDCFCE7),
                  );
                  if (availableWidth < 540) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        heading,
                        Align(
                          alignment: Alignment.centerLeft,
                          child: verified,
                        ),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: heading),
                      const SizedBox(width: 8),
                      verified,
                    ],
                  );
                },
              ),
              const Divider(height: 24),
              Wrap(
                spacing: 22,
                runSpacing: 12,
                children: [
                  _passField(
                    context.tr('Candidate Name'),
                    widget.student.fullName,
                  ),
                  _passField(
                    context.tr('Registration No'),
                    widget.schoolStudentId,
                  ),
                  _passField(
                      context.tr('Section / Room'), context.tr('Grade 8')),
                  _passField(context.tr('Exam Center Code'), '04-2016-MA'),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _passField(String label, String value) => SizedBox(
        width: 220,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF64748B),
                  ),
            ),
            const SizedBox(height: 3),
            Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
          ],
        ),
      );

  Widget _regionalSubjectCard(String subject, StudentExamPaper? paper) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _codes[subject]!,
                      style: const TextStyle(
                        color: Color(0xFF0F766E),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(Icons.history_edu_outlined, size: 19),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                subject == 'English'
                    ? context.tr('English Language')
                    : subject == 'Citizenship'
                        ? context.tr('Citizenship Education')
                        : context.localizedSubject(subject),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                '${paper?.questionCount ?? 0} ${context.tr('questions')} • '
                '${_minutes[subject]} ${context.tr('mins')} • '
                '${context.localizedExamYear(_year)}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  key: ValueKey('regional-unlock-${_codes[subject]}'),
                  onPressed: paper == null ? null : () => _openGateway(paper),
                  child: Text('${context.tr('Unlock Exam')} →'),
                ),
              ),
            ],
          ),
        ),
      );
}
