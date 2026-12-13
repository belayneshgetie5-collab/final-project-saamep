import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/appearance_provider.dart';
import '../../../../core/widgets/dashboard_chrome.dart';
import '../../../auth/domain/entities/auth_user_entity.dart';
import '../../../auth/presentation/navigation/user_role_presentation.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../domain/admin_entities.dart';
import '../../../learning/domain/regional_results.dart';
import '../../../../core/learning/grade8_subjects.dart';
import '../csv_import.dart';
import '../csv_export.dart';
import '../student_score_csv.dart';
import '../../presentation/providers/admin_provider.dart';

class _AdminPalette {
  static const accent = Color(0xFF059669);
  static const accentSoft = Color(0xFFECFDF5);
  static const canvas = Color(0xFFF8FAFC);
  static const surface = Color(0xFFFFFFFF);
  static const raisedSurface = Color(0xFFF8FAFC);
  static const ink = Color(0xFF0F172A);
  static const muted = Color(0xFF475569);
  static const border = Color(0xFFE2E8F0);
  static const green = Color(0xFF65A30D);
  static const pink = Color(0xFFF472B6);
  static const teal = Color(0xFF2DD4BF);
  static const amber = Color(0xFFFFB84D);
  static const rose = Color(0xFFFF7582);
}

ThemeData _adminTheme(ThemeData base, {required bool dark}) {
  final canvas = dark ? const Color(0xFF0F172A) : _AdminPalette.canvas;
  final surface = dark ? const Color(0xFF1E293B) : _AdminPalette.surface;
  final raisedSurface =
      dark ? const Color(0xFF273449) : _AdminPalette.raisedSurface;
  final ink = dark ? const Color(0xFFF8FAFC) : _AdminPalette.ink;
  final muted = dark ? const Color(0xFFCBD5E1) : _AdminPalette.muted;
  final border = dark ? const Color(0xFF334155) : _AdminPalette.border;
  final accentSoft = dark ? const Color(0xFF064E3B) : _AdminPalette.accentSoft;
  final scheme = ColorScheme.fromSeed(
    seedColor: _AdminPalette.accent,
    brightness: dark ? Brightness.dark : Brightness.light,
  ).copyWith(
    primary: _AdminPalette.accent,
    onPrimary: Colors.white,
    secondary: _AdminPalette.green,
    onSecondary: const Color(0xFF1F2937),
    tertiary: _AdminPalette.amber,
    onTertiary: const Color(0xFF211807),
    error: _AdminPalette.rose,
    onError: const Color(0xFF2A1014),
    surface: surface,
    surfaceContainerLowest: canvas,
    surfaceContainerLow: surface,
    surfaceContainer: raisedSurface,
    surfaceContainerHigh: raisedSurface,
    surfaceContainerHighest: dark ? const Color(0xFF334155) : raisedSurface,
    onSurface: ink,
    onSurfaceVariant: muted,
    outline: border,
    outlineVariant: border,
    shadow: Colors.black,
  );
  final textTheme = base.textTheme.copyWith(
    headlineSmall: base.textTheme.headlineSmall?.copyWith(
      color: ink,
      fontWeight: FontWeight.w700,
      letterSpacing: -0.35,
    ),
    titleLarge: base.textTheme.titleLarge?.copyWith(
      color: ink,
      fontWeight: FontWeight.w700,
    ),
    titleMedium: base.textTheme.titleMedium?.copyWith(
      color: ink,
      fontWeight: FontWeight.w600,
    ),
    bodyMedium: base.textTheme.bodyMedium?.copyWith(
      color: muted,
    ),
  );
  OutlineInputBorder inputBorder(Color color, {double width = 1}) =>
      OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: color, width: width),
      );

  return base.copyWith(
    brightness: dark ? Brightness.dark : Brightness.light,
    colorScheme: scheme,
    textTheme: textTheme,
    scaffoldBackgroundColor: canvas,
    canvasColor: canvas,
    appBarTheme: base.appBarTheme.copyWith(
      backgroundColor: surface,
      foregroundColor: ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      shadowColor: Colors.black.withValues(alpha: 0.35),
      centerTitle: false,
      toolbarHeight: 64,
      shape: Border(
        bottom: BorderSide(color: border),
      ),
      titleTextStyle: textTheme.titleLarge?.copyWith(
        color: ink,
        fontSize: 19,
        fontWeight: FontWeight.w700,
      ),
      iconTheme: IconThemeData(color: ink),
      actionsIconTheme: IconThemeData(color: ink),
    ),
    cardTheme: CardThemeData(
      color: surface,
      elevation: 0,
      shadowColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: border),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      elevation: 0,
      backgroundColor: surface,
      indicatorColor: accentSoft,
      indicatorShape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
      ),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith<IconThemeData>(
        (states) => IconThemeData(
          color: states.contains(WidgetState.selected)
              ? _AdminPalette.accent
              : muted,
        ),
      ),
      labelTextStyle: WidgetStateProperty.resolveWith<TextStyle>(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? _AdminPalette.accent
              : muted,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
          fontSize: 12,
        ),
      ),
    ),
    inputDecorationTheme: base.inputDecorationTheme.copyWith(
      filled: true,
      fillColor: raisedSurface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: inputBorder(border),
      enabledBorder: inputBorder(border),
      focusedBorder: inputBorder(_AdminPalette.accent, width: 1.6),
      errorBorder: inputBorder(_AdminPalette.rose, width: 1.4),
      focusedErrorBorder: inputBorder(_AdminPalette.rose, width: 1.6),
      labelStyle: TextStyle(color: muted),
      floatingLabelStyle: const TextStyle(color: _AdminPalette.accent),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: _AdminPalette.accent,
        foregroundColor: const Color(0xFF211807),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: _AdminPalette.accent,
        side: BorderSide(color: border),
        minimumSize: const Size(0, 44),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: base.chipTheme.copyWith(
      backgroundColor: raisedSurface,
      selectedColor: accentSoft,
      labelStyle: TextStyle(color: ink),
      secondaryLabelStyle: const TextStyle(color: _AdminPalette.accent),
      side: BorderSide(color: border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: muted,
      textColor: ink,
      selectedColor: _AdminPalette.accent,
      selectedTileColor: accentSoft,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(12)),
      ),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: _AdminPalette.accent,
      linearTrackColor: raisedSurface,
    ),
    dividerColor: border,
    dialogTheme: DialogThemeData(
      backgroundColor: surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border),
      ),
      titleTextStyle: textTheme.titleLarge,
      contentTextStyle: textTheme.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: raisedSurface,
      contentTextStyle: TextStyle(color: ink),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  static const _sections = [
    'Stats',
    'Students',
    'Parents',
    'Database',
    'Teachers',
    'Settings',
    'Exam Results',
  ];

  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<AdminProvider>().load().catchError((_) {}));
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final auth = context.watch<AuthProvider>();
    final appearance = context.watch<AppearanceProvider?>();
    final isDemoMode = auth.isDemoMode;
    return Theme(
      data: _adminTheme(
        Theme.of(context),
        dark: appearance?.darkMode ??
            (Theme.of(context).brightness == Brightness.dark),
      ),
      child: Scaffold(
        appBar: DashboardChromeHeader(
          title: context.tr('Admin Panel'),
          sections: _sections,
          selectedIndex: _selectedIndex,
          menuTooltip: context.tr('Open admin navigation'),
          onSectionSelected: (index) => setState(() => _selectedIndex = index),
          onSignOut: () => unawaited(_logout(context)),
          showMenuButton: true,
          actions: [
            IconButton(
              tooltip: context.tr('Refresh live admin data'),
              onPressed: provider.isRefreshing
                  ? null
                  : () => _perform(
                        context,
                        provider.refresh,
                        context.tr('Admin data refreshed.'),
                      ),
              icon: provider.isRefreshing
                  ? const SizedBox.square(
                      dimension: 20,
                      child: CircularProgressIndicator(
                        color: _AdminPalette.ink,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.refresh),
            ),
            PopupMenuButton<String>(
              tooltip: context.tr('Account actions'),
              onSelected: (action) async {
                if (action == 'refresh') {
                  await _perform(
                    context,
                    provider.refresh,
                    context.tr('Data refreshed.'),
                  );
                } else if (action == 'logout') {
                  await _logout(context);
                }
              },
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: 'refresh',
                  child: ListTile(
                    leading: Icon(Icons.sync),
                    title: Text(context.tr('Reload admin data')),
                  ),
                ),
                PopupMenuItem(
                  value: 'logout',
                  child: ListTile(
                    leading: const Icon(Icons.logout),
                    title: Text(context.tr(
                      isDemoMode ? 'Switch Demo Actor' : 'Log out',
                    )),
                  ),
                ),
              ],
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 14),
                child: Icon(Icons.account_circle_outlined),
              ),
            ),
          ],
        ),
        body: DashboardChromeBody(
          child: Column(
            children: [
              if (provider.errorMessage != null)
                MaterialBanner(
                  content: Text(provider.errorMessage!),
                  leading: const Icon(Icons.error_outline),
                  actions: [
                    TextButton(
                      onPressed: provider.isRefreshing
                          ? null
                          : () => _perform(
                                context,
                                provider.refresh,
                                context.tr('Admin data refreshed.'),
                              ),
                      child: Text(context.tr('Retry')),
                    ),
                  ],
                ),
              if (provider.isLoading)
                const LinearProgressIndicator(minHeight: 2),
              Expanded(
                child: IndexedStack(
                  index: _selectedIndex,
                  children: [
                    _StatsTab(onNavigate: (index) {
                      setState(() => _selectedIndex = index);
                    }),
                    const _StudentsTab(),
                    const _ParentsTab(),
                    const _DatabaseTab(),
                    const _TeachersTab(),
                    const _SettingsTab(),
                    const _RegionalResultsTab(),
                  ],
                ),
              ),
            ],
          ),
        ),
        drawer: Drawer(
          child: SafeArea(
            child: Column(
              children: [
                DrawerHeader(
                  decoration: const BoxDecoration(color: _AdminPalette.surface),
                  child: Center(
                    child: Material(
                      color: _AdminPalette.surface,
                      child: ListTile(
                        leading: Icon(Icons.admin_panel_settings, size: 36),
                        title: Text(context.tr('SAAMEP Admin')),
                        subtitle: Text(context.tr('MAU Community School')),
                        textColor: _AdminPalette.ink,
                        iconColor: _AdminPalette.accent,
                      ),
                    ),
                  ),
                ),
                for (var index = 0; index < _sections.length; index++)
                  ListTile(
                    selected: index == _selectedIndex,
                    leading: Icon(_sectionIcon(index)),
                    title: Text(context.tr(_sections[index])),
                    onTap: () {
                      Navigator.pop(context);
                      setState(() => _selectedIndex = index);
                    },
                  ),
                const Spacer(),
                ListTile(
                  leading: const Icon(Icons.logout),
                  title: Text(context.tr(
                    isDemoMode ? 'Switch Demo Actor' : 'Log out',
                  )),
                  onTap: () {
                    Navigator.pop(context);
                    unawaited(_logout(context));
                  },
                ),
              ],
            ),
          ),
        ),
        bottomNavigationBar: DashboardChromeFooter(
          child: _AdminBottomNavigation(
            selectedIndex: _selectedIndex,
            sections: _sections,
            iconFor: _sectionIcon,
            onSelected: (index) => setState(() => _selectedIndex = index),
          ),
        ),
      ),
    );
  }

  IconData _sectionIcon(int index) => switch (index) {
        0 => Icons.insights_outlined,
        1 => Icons.school_outlined,
        2 => Icons.family_restroom_outlined,
        3 => Icons.storage_outlined,
        4 => Icons.cast_for_education_outlined,
        5 => Icons.settings_outlined,
        _ => Icons.fact_check_outlined,
      };

  Future<void> _logout(BuildContext context) async {
    try {
      await context.read<AuthProvider>().logout();
    } catch (error) {
      if (context.mounted) {
        _showMessage(context, error.toString(), isError: true);
      }
    } finally {
      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/login', (_) => false);
      }
    }
  }
}

class _AdminBottomNavigation extends StatelessWidget {
  const _AdminBottomNavigation({
    required this.selectedIndex,
    required this.sections,
    required this.iconFor,
    required this.onSelected,
  });

  final int selectedIndex;
  final List<String> sections;
  final IconData Function(int) iconFor;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth >= 720) {
            return NavigationBar(
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelected,
              destinations: [
                for (var index = 0; index < sections.length; index++)
                  NavigationDestination(
                    icon: Icon(iconFor(index)),
                    label: context.tr(sections[index]),
                  ),
              ],
            );
          }
          return Material(
            color: _AdminPalette.surface,
            elevation: 8,
            child: SafeArea(
              top: false,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (var index = 0; index < sections.length; index++)
                      SizedBox(
                        width: 84,
                        height: 64,
                        child: InkWell(
                          onTap: () => onSelected(index),
                          child: Container(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selectedIndex == index
                                  ? _AdminPalette.accentSoft
                                  : Colors.transparent,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  iconFor(index),
                                  color: selectedIndex == index
                                      ? _AdminPalette.accent
                                      : _AdminPalette.muted,
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  context.tr(sections[index]),
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: selectedIndex == index
                                        ? FontWeight.w700
                                        : FontWeight.w500,
                                    color: selectedIndex == index
                                        ? _AdminPalette.accent
                                        : _AdminPalette.muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
}

class _StatsTab extends StatelessWidget {
  const _StatsTab({required this.onNavigate});

  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final stats = provider.analytics;
    if (stats == null && !provider.isLoading) {
      return _LoadError(
          onRetry: () => _perform(
                context,
                provider.refresh,
                context.tr('Analytics refreshed.'),
              ));
    }
    if (stats == null) return const Center(child: CircularProgressIndicator());

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(context.tr('Platform Analytics'),
            style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(
          context.tr('Real-time data across all roles'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        Text(context.tr('Community Overview'),
            style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 4),
        Text(
          context.tr('A live view of the MAU Community School platform.'),
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            const columns = 2;
            const spacing = 12.0;
            final width =
                (constraints.maxWidth - spacing * (columns - 1)) / columns;
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: [
                _KpiCard(
                  width: width,
                  title: context.tr('Total Students'),
                  value: '${stats.totalStudents}',
                  icon: Icons.school,
                  accentColor: _AdminPalette.accent,
                  onTap: () => onNavigate(1),
                ),
                _KpiCard(
                  width: width,
                  title: context.tr('Active Students'),
                  value: '${stats.activeStudents}',
                  icon: Icons.verified_user_outlined,
                  accentColor: _AdminPalette.green,
                  onTap: () => onNavigate(1),
                ),
                _KpiCard(
                  width: width,
                  title: context.tr('Pending Students'),
                  value: '${stats.pendingStudents}',
                  icon: Icons.pending_actions,
                  accentColor: _AdminPalette.amber,
                  onTap: () => onNavigate(1),
                ),
                _KpiCard(
                  width: width,
                  title: context.tr('Total Teachers'),
                  value: '${stats.totalTeachers}',
                  icon: Icons.cast_for_education,
                  accentColor: _AdminPalette.green,
                  onTap: () => onNavigate(4),
                ),
                _KpiCard(
                  width: width,
                  title: context.tr('Total Parents'),
                  value: '${stats.totalParents}',
                  icon: Icons.family_restroom,
                  accentColor: _AdminPalette.pink,
                  onTap: () => onNavigate(2),
                ),
                _KpiCard(
                  width: width,
                  title: context.tr('Platform Status'),
                  value:
                      context.tr(stats.platformOnline ? 'Online' : 'Offline'),
                  icon:
                      stats.platformOnline ? Icons.cloud_done : Icons.cloud_off,
                  accentColor: stats.platformOnline
                      ? _AdminPalette.teal
                      : _AdminPalette.rose,
                  onTap: () => onNavigate(3),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 22),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('Grade Distribution'),
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  context.tr(
                      'How all students are performing across the platform'),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 16),
                LayoutBuilder(
                  builder: (context, constraints) {
                    const spacing = 8.0;
                    final metricWidth =
                        (constraints.maxWidth - spacing * 2) / 3;
                    return Wrap(
                      spacing: spacing,
                      runSpacing: spacing,
                      children: [
                        _DistributionMetric(
                          width: metricWidth,
                          label: context.tr('Excellent'),
                          percentage: stats.excellentPercent,
                          color: _AdminPalette.green,
                        ),
                        _DistributionMetric(
                          width: metricWidth,
                          label: context.tr('Good'),
                          percentage: stats.goodPercent,
                          color: _AdminPalette.accent,
                        ),
                        _DistributionMetric(
                          width: metricWidth,
                          label: context.tr('At Risk'),
                          percentage: stats.atRiskPercent,
                          color: _AdminPalette.rose,
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('Platform-Wide Student Performance'),
                    style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  stats.scoredStudents == 0
                      ? context.tr('No student scores have been recorded yet.')
                      : '${stats.scoredStudents} '
                          '${context.tr('students with scores')} • '
                          '${stats.totalScores} ${context.tr('assessments')} • '
                          '${context.tr('average')} ${stats.averageScore}%',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 14),
                Center(
                  child: _PerformanceDonut(
                    excellent: stats.excellentPercent,
                    good: stats.goodPercent,
                    atRisk: stats.atRiskPercent,
                    centerLabel: '${stats.scoredStudents}',
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  '${context.tr('At-risk threshold:')} '
                  '<${provider.settings?.atRiskThreshold ?? 50}%',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Gender-Based Quiz Performance'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 10),
                if (stats.genderPerformance.isEmpty)
                  Text(context.tr(
                    'No completed quiz attempts have been recorded.',
                  ))
                else
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: stats.genderPerformance.entries.map((entry) {
                      return Chip(
                        label: Text(
                          '${context.tr(entry.key)}: ${entry.value}% '
                          '${context.tr('average')}',
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _StudentsTab extends StatefulWidget {
  const _StudentsTab();

  @override
  State<_StudentsTab> createState() => _StudentsTabState();
}

class _StudentsTabState extends State<_StudentsTab> {
  final _search = TextEditingController();
  AccountStatus? _status;
  bool _atRiskOnly = false;
  final _section = TextEditingController();
  final _minimumScore = TextEditingController();
  final _maximumScore = TextEditingController();
  String? _gender;

  @override
  void dispose() {
    _search.dispose();
    _section.dispose();
    _minimumScore.dispose();
    _maximumScore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final students = provider.filteredUsers(
      role: UserRole.student,
      status: _status,
      search: _search.text,
      atRiskOnly: _atRiskOnly,
      section: _section.text,
      gender: _gender,
      minimumScore: int.tryParse(_minimumScore.text.trim()),
      maximumScore: int.tryParse(_maximumScore.text.trim()),
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _TabHeading(
          title: context.tr('Students'),
          subtitle: '${students.length} ${context.tr('matching records')}',
          actions: [
            OutlinedButton.icon(
              onPressed: () => _recordScore(context, provider),
              icon: const Icon(Icons.edit_note),
              label: Text(context.tr('Record Score')),
            ),
            OutlinedButton.icon(
              onPressed: provider.isImportingScores
                  ? null
                  : () => _uploadScores(context, provider),
              icon: provider.isImportingScores
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.upload_file_outlined),
              label: Text(
                context.tr(
                  provider.isImportingScores ? 'Importing...' : 'Upload CSV',
                ),
              ),
            ),
            OutlinedButton.icon(
              onPressed: () => _exportStudents(context, students, provider),
              icon: const Icon(Icons.download_outlined),
              label: Text(context.tr('Export Filtered CSV')),
            ),
          ],
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FilterBar(
                  searchController: _search,
                  status: _status,
                  onStatusChanged: (value) => setState(() => _status = value),
                  onSearchChanged: (_) => setState(() {}),
                  atRiskOnly: _atRiskOnly,
                  onAtRiskChanged: (value) =>
                      setState(() => _atRiskOnly = value),
                ),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final availableWidth = constraints.maxWidth;
                    final gradeWidth =
                        availableWidth < 220 ? availableWidth : 220.0;
                    final genderWidth =
                        availableWidth < 220 ? availableWidth : 220.0;
                    final scoreWidth =
                        availableWidth < 220 ? availableWidth : 220.0;
                    return Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        SizedBox(
                          width: gradeWidth,
                          child: TextField(
                            controller: _section,
                            decoration: InputDecoration(
                              labelText: context.tr('Grade / section'),
                              prefixIcon: Icon(Icons.class_outlined),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        SizedBox(
                          width: genderWidth,
                          child: DropdownButtonFormField<String?>(
                            initialValue: _gender,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: context.tr('Gender'),
                            ),
                            items: [
                              DropdownMenuItem<String?>(
                                value: null,
                                child: Text(context.tr('All genders')),
                              ),
                              DropdownMenuItem(
                                value: 'Female',
                                child: Text(context.tr('Female')),
                              ),
                              DropdownMenuItem(
                                value: 'Male',
                                child: Text(context.tr('Male')),
                              ),
                              DropdownMenuItem(
                                value: 'Other',
                                child: Text(context.tr('Other')),
                              ),
                              DropdownMenuItem(
                                value: 'Prefer not to say',
                                child: Text(context.tr('Prefer not to say')),
                              ),
                            ],
                            onChanged: (value) =>
                                setState(() => _gender = value),
                          ),
                        ),
                        SizedBox(
                          width: scoreWidth,
                          child: TextField(
                            controller: _minimumScore,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: context.tr('Min average score (%)'),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        SizedBox(
                          width: scoreWidth,
                          child: TextField(
                            controller: _maximumScore,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: context.tr('Max average score (%)'),
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _resetFilters,
                          icon: const Icon(Icons.filter_alt_off_outlined),
                          label: Text(context.tr('Reset Filters')),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
        if (students.isEmpty)
          _EmptyState(
            context.tr('No student records match these filters.'),
            actionLabel: context.tr('Reset Filters'),
            onAction: _resetFilters,
          )
        else
          ...students.map((student) {
            final scores = provider.scores
                .where((score) => score.studentUserId == student.id)
                .toList();
            final averageScore = scores.isEmpty
                ? null
                : scores
                        .map((score) => score.percentage)
                        .reduce((left, right) => left + right) /
                    scores.length;
            return _UserCard(
              user: student,
              secondary: student.gradeSection ??
                  context.tr('Grade / section not recorded'),
              averageScore: averageScore,
              atRiskThreshold: provider.settings?.atRiskThreshold ?? 50,
              canApprove: student.status == AccountStatus.pending,
              onApprove: () => _approveStudent(context, provider, student),
              onReject: () => _confirmAndRun(
                context,
                title: context.tr('Reject student registration?'),
                message:
                    '${context.tr('This removes the pending account for')} '
                    '${student.fullName}.',
                action: () => provider.rejectPendingUser(student.id),
                success:
                    context.tr('Student registration rejected and removed.'),
              ),
              onToggle: () => _perform(
                context,
                () => provider.setUserStatus(
                  student.id,
                  student.isActive
                      ? AccountStatus.suspended
                      : AccountStatus.active,
                ),
                context.tr(
                  student.isActive
                      ? 'Student suspended.'
                      : 'Student activated.',
                ),
              ),
              onEdit: () => _editUser(context, provider, student),
              onDelete: () => _confirmAndRun(
                context,
                title: context.tr('Delete student account?'),
                message: context.tr(
                  'This permanently removes the account and linked scores.',
                ),
                action: () => provider.deleteUser(student.id),
                success: context.tr('Student account deleted.'),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _recordScore(
    BuildContext context,
    AdminProvider provider,
  ) async {
    final students = provider.users
        .where(
          (user) =>
              user.role == UserRole.student &&
              user.status == AccountStatus.active,
        )
        .toList();
    if (students.isEmpty) {
      _showMessage(context,
          context.tr('Approve an active student before recording scores.'),
          isError: true);
      return;
    }
    final result = await showDialog<_ScoreFormResult>(
      context: context,
      builder: (_) => _RecordScoreDialog(students: students),
    );
    if (result == null || !context.mounted) return;
    await _perform(
      context,
      () => provider.recordScore(
        studentUserId: result.studentId,
        subject: result.subject,
        assessment: result.assessment,
        score: result.score,
        maximumScore: result.maximumScore,
      ),
      context.tr('Student score saved.'),
    );
  }

  void _resetFilters() {
    setState(() {
      _search.clear();
      _status = null;
      _atRiskOnly = false;
      _section.clear();
      _gender = null;
      _minimumScore.clear();
      _maximumScore.clear();
    });
  }

  void _exportStudents(
    BuildContext context,
    List<AdminUser> students,
    AdminProvider provider,
  ) {
    final minimum = _minimumScore.text.trim();
    final maximum = _maximumScore.text.trim();
    if ((minimum.isNotEmpty && int.tryParse(minimum) == null) ||
        (maximum.isNotEmpty && int.tryParse(maximum) == null)) {
      _showMessage(
        context,
        context.tr('Enter whole-number score limits from 0 to 100.'),
        isError: true,
      );
      return;
    }
    final minValue = int.tryParse(minimum);
    final maxValue = int.tryParse(maximum);
    if ((minValue != null && (minValue < 0 || minValue > 100)) ||
        (maxValue != null && (maxValue < 0 || maxValue > 100)) ||
        (minValue != null && maxValue != null && minValue > maxValue)) {
      _showMessage(
        context,
        context.tr(
          'Score limits must be 0–100 and minimum cannot exceed maximum.',
        ),
        isError: true,
      );
      return;
    }
    try {
      downloadCsv(
        'saamep-filtered-students.csv',
        _studentsCsv(
          context,
          students,
          provider.scores.where((score) => score.source == 'quiz').toList(),
        ),
      );
      _showMessage(
        context,
        '${students.length} ${context.tr('filtered students exported.')}',
      );
    } catch (error) {
      _showMessage(context, error.toString(), isError: true);
    }
  }

  Future<void> _uploadScores(
    BuildContext context,
    AdminProvider provider,
  ) async {
    try {
      final file = await pickCsvFile();
      if (file == null || !context.mounted) return;
      if (file.contents.length > 1024 * 1024) {
        throw FormatException(context.tr('CSV uploads are limited to 1 MB.'));
      }
      final drafts = parseStudentScoreCsv(file.contents, provider.users);
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(context.tr('Import student scores?')),
          content: Text(
            '${context.tr('Import')} ${drafts.length} '
            '${context.tr('scores from')} "${file.name}". '
            '${context.tr('The file must have username, subject, assessment, score, and maximumScore columns.')}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.tr('Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.tr('Import scores')),
            ),
          ],
        ),
      );
      if (confirmed != true || !context.mounted) return;
      final count = await provider.importScores(drafts);
      if (context.mounted) {
        _showMessage(
          context,
          '${context.tr('Imported')} $count '
          '${context.tr('scores from')} ${file.name}.',
        );
      }
    } catch (error) {
      if (context.mounted) {
        _showMessage(context, error.toString(), isError: true);
      }
    }
  }

  Future<void> _approveStudent(
    BuildContext context,
    AdminProvider provider,
    AdminUser student,
  ) async {
    final gradeSection = await showDialog<String>(
      context: context,
      builder: (context) => _GradeVerificationDialog(student: student),
    );
    if (gradeSection == null || !context.mounted) return;
    await _perform(
      context,
      () => provider.setUserStatus(
        student.id,
        AccountStatus.active,
        gradeSection: gradeSection,
      ),
      context.tr('Student grade verified and account approved.'),
    );
  }
}

class _GradeVerificationDialog extends StatefulWidget {
  const _GradeVerificationDialog({required this.student});

  final AdminUser student;

  @override
  State<_GradeVerificationDialog> createState() =>
      _GradeVerificationDialogState();
}

class _GradeVerificationDialogState extends State<_GradeVerificationDialog> {
  late final TextEditingController _section;
  late int _grade;

  @override
  void initState() {
    super.initState();
    _grade = AppConstants.gradeLevel(widget.student.gradeSection);
    _section = TextEditingController(
      text: _sectionFromGradeSection(widget.student.gradeSection),
    );
  }

  @override
  void dispose() {
    _section.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.tr('Verify student grade')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${context.tr('Confirm the official grade and section for')} '
              '${widget.student.fullName} '
              '${context.tr('before approving this account.')}',
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              initialValue: _grade,
              decoration: InputDecoration(
                labelText: context.tr('Official grade'),
              ),
              items: AppConstants.gradeLevels
                  .map((grade) => DropdownMenuItem<int>(
                        value: grade,
                        child: Text(AppConstants.gradeLabel(grade)),
                      ))
                  .toList(),
              onChanged: (value) {
                if (value != null) setState(() => _grade = value);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _section,
              decoration: InputDecoration(
                labelText: context.tr('Section (optional)'),
                hintText: 'A',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: _submit,
            child: Text(context.tr('Verify and approve')),
          ),
        ],
      );

  void _submit() {
    final value =
        _gradeSectionValue(AppConstants.gradeLabel(_grade), _section.text);
    if (!_isValidAdminGradeSection(value)) {
      _showMessage(
        context,
        context.tr('Enter an official grade such as "Grade 8 / Section A".'),
        isError: true,
      );
      return;
    }
    Navigator.pop(context, value);
  }
}

class _ParentsTab extends StatefulWidget {
  const _ParentsTab();

  @override
  State<_ParentsTab> createState() => _ParentsTabState();
}

class _ParentsTabState extends State<_ParentsTab> {
  final _search = TextEditingController();
  AccountStatus? _status;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final parents = provider.filteredUsers(
      role: UserRole.parent,
      status: _status,
      search: _search.text,
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _TabHeading(
          title: context.tr('Parents'),
          subtitle: context.tr('Approval queue and verified family links'),
        ),
        _FilterBar(
          searchController: _search,
          status: _status,
          onStatusChanged: (value) => setState(() => _status = value),
          onSearchChanged: (_) => setState(() {}),
        ),
        _ParentLinkForm(provider: provider),
        const SizedBox(height: 16),
        Text(context.tr('Parent accounts'),
            style: Theme.of(context).textTheme.titleLarge),
        if (parents.isEmpty)
          _EmptyState(context.tr('No parent records match these filters.'))
        else
          ...parents.map((parent) {
            final link = provider.links.where(
              (item) => item.parentUserId == parent.id,
            );
            final linkedStudent = link.isEmpty ? null : link.first;
            return _UserCard(
              user: parent,
              secondary: linkedStudent == null
                  ? context.tr('No student link')
                  : '${context.tr('Linked to')} '
                      '@${linkedStudent.studentUsername} '
                      '(${_statusLabel(context, linkedStudent.status)})',
              canApprove: parent.status == AccountStatus.pending,
              onApprove: () async {
                await _perform(
                  context,
                  () => provider.setUserStatus(parent.id, AccountStatus.active),
                  context.tr('Parent account approved.'),
                );
                if (linkedStudent != null &&
                    context.mounted &&
                    linkedStudent.status == AccountStatus.pending) {
                  await _perform(
                    context,
                    () => provider.setLinkStatus(
                      linkedStudent.id,
                      AccountStatus.active,
                    ),
                    context.tr('Parent-student link approved.'),
                  );
                }
              },
              onReject: () => _confirmAndRun(
                context,
                title: context.tr('Reject parent registration?'),
                message: context.tr(
                  'This removes the pending parent account and its link request.',
                ),
                action: () => provider.rejectPendingUser(parent.id),
                success:
                    context.tr('Parent registration rejected and removed.'),
              ),
              onToggle: () => _perform(
                context,
                () => provider.setUserStatus(
                  parent.id,
                  parent.isActive
                      ? AccountStatus.suspended
                      : AccountStatus.active,
                ),
                context.tr(
                  parent.isActive ? 'Parent suspended.' : 'Parent activated.',
                ),
              ),
              onEdit: () => _editUser(context, provider, parent),
              onDelete: () => _confirmAndRun(
                context,
                title: context.tr('Delete parent account?'),
                message: context.tr(
                  'This permanently removes the parent and their links.',
                ),
                action: () => provider.deleteUser(parent.id),
                success: context.tr('Parent account deleted.'),
              ),
            );
          }),
        const SizedBox(height: 20),
        Text(context.tr('Parent-student link requests'),
            style: Theme.of(context).textTheme.titleLarge),
        if (provider.links.isEmpty)
          _EmptyState(context.tr('There are no parent-student links.'))
        else
          ...provider.links.map(
            (link) => Card(
              child: ListTile(
                title: Text('${link.parentFullName} → ${link.studentFullName}'),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '@${link.parentUsername} → @${link.studentUsername}',
                    ),
                    const SizedBox(height: 6),
                    _StatusBadge(
                      label: _statusLabel(context, link.status),
                      color: _statusColor(link.status),
                    ),
                  ],
                ),
                trailing: link.status == AccountStatus.pending
                    ? Wrap(
                        children: [
                          IconButton(
                            tooltip: context.tr('Verify link'),
                            onPressed: () => _perform(
                              context,
                              () => provider.setLinkStatus(
                                link.id,
                                AccountStatus.active,
                              ),
                              context.tr('Parent-student link verified.'),
                            ),
                            icon: const Icon(Icons.verified_outlined),
                          ),
                          IconButton(
                            tooltip: context.tr('Reject link'),
                            onPressed: () => _perform(
                              context,
                              () => provider.setLinkStatus(
                                link.id,
                                AccountStatus.suspended,
                              ),
                              context.tr('Parent-student link rejected.'),
                            ),
                            icon: const Icon(Icons.link_off),
                          ),
                        ],
                      )
                    : _StatusBadge(
                        label: _statusLabel(context, link.status),
                        color: _statusColor(link.status),
                      ),
              ),
            ),
          ),
      ],
    );
  }
}

class _ParentLinkForm extends StatefulWidget {
  const _ParentLinkForm({required this.provider});

  final AdminProvider provider;

  @override
  State<_ParentLinkForm> createState() => _ParentLinkFormState();
}

class _ParentLinkFormState extends State<_ParentLinkForm> {
  String? _parentId;
  String? _studentId;

  @override
  Widget build(BuildContext context) {
    final parents = widget.provider.users
        .where((user) => user.role == UserRole.parent)
        .toList();
    final students = widget.provider.users
        .where((user) => user.role == UserRole.student)
        .toList();
    final existingLinks = widget.provider.links.where(
      (link) =>
          link.parentUserId == _parentId && link.studentUserId == _studentId,
    );
    final existingLink = existingLinks.isEmpty ? null : existingLinks.first;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('Verify or create a parent-student link'),
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: parents.any((user) => user.id == _parentId)
                  ? _parentId
                  : null,
              decoration: InputDecoration(
                labelText: context.tr('Parent account'),
              ),
              items: parents
                  .map((user) => DropdownMenuItem(
                        value: user.id,
                        child: Text(
                          '${user.fullName} (@${user.username})',
                          maxLines: 2,
                          softWrap: true,
                        ),
                      ))
                  .toList(),
              onChanged: (value) => setState(() => _parentId = value),
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: students.any((user) => user.id == _studentId)
                  ? _studentId
                  : null,
              decoration: InputDecoration(
                labelText: context.tr('Student account'),
              ),
              items: students
                  .map((user) => DropdownMenuItem(
                        value: user.id,
                        child: Text(
                          '${user.fullName} (@${user.username})',
                          maxLines: 2,
                          softWrap: true,
                        ),
                      ))
                  .toList(),
              onChanged: (value) => setState(() => _studentId = value),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _parentId == null ||
                      _studentId == null ||
                      existingLink?.status == AccountStatus.pending ||
                      existingLink?.status == AccountStatus.active
                  ? null
                  : () async {
                      try {
                        final link =
                            await widget.provider.createParentStudentLink(
                          parentUserId: _parentId!,
                          studentUserId: _studentId!,
                        );
                        if (context.mounted) {
                          _showMessage(
                            context,
                            link.status == AccountStatus.active
                                ? context.tr(
                                    'Parent-student link is already verified.',
                                  )
                                : context.tr(
                                    'Parent-student link created for review.',
                                  ),
                          );
                        }
                      } catch (error) {
                        if (context.mounted) {
                          _showMessage(
                            context,
                            error.toString(),
                            isError: true,
                          );
                        }
                      }
                    },
              icon: const Icon(Icons.link),
              label: Text(
                existingLink?.status == AccountStatus.active
                    ? context.tr('Link already verified')
                    : existingLink?.status == AccountStatus.pending
                        ? context.tr('Link request pending')
                        : context.tr('Create pending link'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DatabaseTab extends StatelessWidget {
  const _DatabaseTab();

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final database = provider.database;
    if (database == null) {
      return provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : _LoadError(
              onRetry: () => _perform(
                context,
                provider.refresh,
                context.tr('Database status refreshed.'),
              ),
            );
    }
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _TabHeading(
          title: context.tr('Database'),
          subtitle: context.tr(
            'Live persistence, table counts, sync and recovery actions',
          ),
        ),
        Card(
          child: ListTile(
            leading: Icon(
              database.online ? Icons.cloud_done : Icons.cloud_off,
              color: database.online ? _AdminPalette.green : _AdminPalette.rose,
            ),
            title: Text('${database.databaseName} • '
                '${context.tr(database.online ? 'Available' : 'Unavailable')}'),
            subtitle: Text(
              '${context.tr('Health check:')} '
              '${database.serverTime.toLocal()}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            trailing: IconButton(
              tooltip: context.tr('Check health and refresh records'),
              onPressed: () => _perform(
                context,
                provider.refresh,
                context.tr('Database health and records refreshed.'),
              ),
              icon: const Icon(Icons.sync),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (database.recordCounts.isEmpty)
          _EmptyState(context.tr('No table status is available.'))
        else
          ...database.recordCounts.entries.map(
            (entry) => Card(
              child: ListTile(
                leading: const Icon(Icons.table_chart_outlined),
                title: Text(entry.key),
                trailing: Text(
                  '${entry.value} ${context.tr('records')}',
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        Text(context.tr('Maintenance actions'),
            style: Theme.of(context).textTheme.titleLarge),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: () {
                try {
                  final rows = <List<String>>[
                    [context.tr('Table'), context.tr('Record count')],
                    for (final entry in database.recordCounts.entries)
                      [entry.key, '${entry.value}'],
                  ];
                  downloadCsv(
                    'saamep-database-inspection.csv',
                    rows.map((row) => row.map(_csvCell).join(',')).join('\r\n'),
                  );
                  _showMessage(
                    context,
                    context.tr('Database inventory exported.'),
                  );
                } catch (error) {
                  _showMessage(context, error.toString(), isError: true);
                }
              },
              icon: const Icon(Icons.download_outlined),
              label: Text(context.tr('Export table inventory CSV')),
            ),
            FilledButton.tonalIcon(
              onPressed: () => _confirmAndRun(
                context,
                title: context.tr('Seed empty student score data?'),
                message: context.tr(
                  'This adds sample diagnostic scores only where a student has no recorded scores.',
                ),
                action: () async {
                  await provider.seedDatabase();
                },
                success: context.tr('Sample student scores seeded.'),
              ),
              icon: const Icon(Icons.playlist_add),
              label: Text(context.tr('Seed empty score data')),
            ),
            OutlinedButton.icon(
              onPressed: () => _confirmAndRun(
                context,
                title: context.tr('Create a database backup?'),
                message: context.tr(
                  'A point-in-time database snapshot will be stored for administrator recovery.',
                ),
                action: () async {
                  await provider.createBackup();
                },
                success: context.tr('Database backup created.'),
              ),
              icon: const Icon(Icons.backup_outlined),
              label: Text(context.tr('Create database backup')),
            ),
            OutlinedButton.icon(
              onPressed: () => _confirmAndRun(
                context,
                title: context.tr('Reset demo score records?'),
                message: context.tr(
                  'Only records tagged as seeded demo scores will be removed. Real accounts and student scores are preserved.',
                ),
                action: () async {
                  await provider.resetDemoScores();
                },
                success: context.tr('Seeded demo data reset.'),
              ),
              icon: const Icon(Icons.restart_alt),
              label: Text(context.tr('Reset seeded demo scores')),
            ),
          ],
        ),
        if (database.lastBackupAt != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              '${context.tr('Last backup:')} '
              '${database.lastBackupAt!.toLocal()}',
            ),
          ),
      ],
    );
  }
}

class _TeachersTab extends StatefulWidget {
  const _TeachersTab();

  @override
  State<_TeachersTab> createState() => _TeachersTabState();
}

class _TeachersTabState extends State<_TeachersTab> {
  final _search = TextEditingController();
  AccountStatus? _status;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final teachers = provider.filteredUsers(
      role: UserRole.teacher,
      status: _status,
      search: _search.text,
    );
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _TabHeading(
          title: context.tr('Teachers'),
          subtitle: '${teachers.length} ${context.tr('matching records')}',
          actions: [
            FilledButton.icon(
              onPressed: () => _createTeacher(context, provider),
              icon: const Icon(Icons.person_add_alt),
              label: Text(context.tr('Create teacher')),
            ),
          ],
        ),
        _FilterBar(
          searchController: _search,
          status: _status,
          onStatusChanged: (value) => setState(() => _status = value),
          onSearchChanged: (_) => setState(() {}),
        ),
        if (teachers.isEmpty)
          _EmptyState(context.tr('No teacher records match these filters.'))
        else
          ...teachers.map(
            (teacher) => _UserCard(
              user: teacher,
              secondary:
                  teacher.department ?? context.tr('MAU Community School'),
              onToggle: () => _perform(
                context,
                () => provider.setUserStatus(
                  teacher.id,
                  teacher.isActive
                      ? AccountStatus.suspended
                      : AccountStatus.active,
                ),
                context.tr(
                  teacher.isActive
                      ? 'Teacher suspended.'
                      : 'Teacher activated.',
                ),
              ),
              onEdit: () => _editUser(context, provider, teacher),
              onResetPassword: () => _resetPassword(context, provider, teacher),
              onDelete: () => _confirmAndRun(
                context,
                title: context.tr('Delete teacher account?'),
                message: context.tr('This permanently removes the account.'),
                action: () => provider.deleteUser(teacher.id),
                success: context.tr('Teacher account deleted.'),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _createTeacher(
    BuildContext context,
    AdminProvider provider,
  ) async {
    final result = await showDialog<_TeacherFormResult>(
      context: context,
      builder: (_) => const _TeacherFormDialog(),
    );
    if (result == null || !context.mounted) return;
    await _perform(
      context,
      () => provider.createTeacher(
        fullName: result.fullName,
        username: result.username,
        email: result.email,
        password: result.password,
        department: result.department,
      ),
      context.tr('Teacher account created and activated.'),
    );
  }
}

class _SettingsTab extends StatefulWidget {
  const _SettingsTab();

  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  final _threshold = TextEditingController();
  bool _approvalRequired = true;
  int _sessionCacheMinutes = 1440;
  String? _loadedSettings;

  @override
  void dispose() {
    _threshold.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AdminProvider>();
    final settings = provider.settings;
    if (settings == null) {
      return provider.isLoading
          ? const Center(child: CircularProgressIndicator())
          : _LoadError(
              onRetry: () => _perform(
                context,
                provider.refresh,
                context.tr('Platform settings refreshed.'),
              ),
            );
    }
    final signature =
        '${settings.atRiskThreshold}:${settings.approvalRequired}:${settings.sessionCacheMinutes}';
    if (_loadedSettings != signature) {
      _loadedSettings = signature;
      _threshold.text = '${settings.atRiskThreshold}';
      _approvalRequired = settings.approvalRequired;
      _sessionCacheMinutes = settings.sessionCacheMinutes;
    }
    const cacheDurations = [60, 360, 1440, 10080];
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _TabHeading(
          title: context.tr('Settings'),
          subtitle: context.tr(
            'Persisted platform policy and session configuration',
          ),
        ),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: _threshold,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: context.tr('At-risk threshold (%)'),
                    helperText: context.tr(
                      'Students below this score are flagged at risk.',
                    ),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(context.tr(
                    'Require admin approval for Parent registrations',
                  )),
                  subtitle: Text(context.tr(
                    'Students always require Admin-assigned grade approval. When disabled, new Parent accounts activate automatically.',
                  )),
                  value: _approvalRequired,
                  onChanged: (value) =>
                      setState(() => _approvalRequired = value),
                ),
                DropdownButtonFormField<int>(
                  initialValue: _sessionCacheMinutes,
                  decoration: InputDecoration(
                    labelText: context.tr('Offline session cache duration'),
                  ),
                  items: [
                    if (!cacheDurations.contains(_sessionCacheMinutes))
                      DropdownMenuItem(
                        value: _sessionCacheMinutes,
                        child: Text(
                          '$_sessionCacheMinutes ${context.tr('minutes')}',
                        ),
                      ),
                    DropdownMenuItem(
                      value: 60,
                      child: Text(context.tr('1 hour')),
                    ),
                    DropdownMenuItem(
                      value: 360,
                      child: Text(context.tr('6 hours')),
                    ),
                    DropdownMenuItem(
                      value: 1440,
                      child: Text(context.tr('24 hours')),
                    ),
                    DropdownMenuItem(
                      value: 10080,
                      child: Text(context.tr('7 days')),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _sessionCacheMinutes = value);
                    }
                  },
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => _save(context, provider),
                  icon: const Icon(Icons.save_outlined),
                  label: Text(context.tr('Save platform settings')),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _save(BuildContext context, AdminProvider provider) async {
    final threshold = int.tryParse(_threshold.text.trim());
    if (threshold == null || threshold < 0 || threshold > 100) {
      _showMessage(
          context, context.tr('At-risk threshold must be between 0 and 100.'),
          isError: true);
      return;
    }
    await _perform(
      context,
      () => provider.saveSettings(
        AdminPlatformSettings(
          atRiskThreshold: threshold,
          approvalRequired: _approvalRequired,
          sessionCacheMinutes: _sessionCacheMinutes,
        ),
      ),
      context.tr('Platform settings saved.'),
    );
  }
}

class _KpiCard extends StatelessWidget {
  const _KpiCard({
    required this.width,
    required this.title,
    required this.value,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  final double width;
  final String title;
  final String value;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 18,
                        backgroundColor: accentColor.withValues(alpha: 0.1),
                        foregroundColor: accentColor,
                        child: Icon(icon, size: 20),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: Theme.of(context).textTheme.bodySmall,
                          maxLines: 2,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    value,
                    style: Theme.of(context)
                        .textTheme
                        .headlineSmall
                        ?.copyWith(color: accentColor),
                  ),
                  Text(context.tr('tap to view')),
                ],
              ),
            ),
          ),
        ),
      );
}

class _DistributionMetric extends StatelessWidget {
  const _DistributionMetric({
    required this.width,
    required this.label,
    required this.percentage,
    required this.color,
  });

  final double width;
  final String label;
  final int percentage;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$percentage%',
                style: TextStyle(
                  color: color,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
}

class _PerformanceDonut extends StatelessWidget {
  const _PerformanceDonut({
    required this.excellent,
    required this.good,
    required this.atRisk,
    required this.centerLabel,
  });

  final int excellent;
  final int good;
  final int atRisk;
  final String centerLabel;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 188,
        height: 188,
        child: CustomPaint(
          painter: _PerformanceDonutPainter(
            excellent: excellent.toDouble(),
            good: good.toDouble(),
            atRisk: atRisk.toDouble(),
          ),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  centerLabel,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: _AdminPalette.ink,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                Text(
                  context.tr('students'),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: _AdminPalette.muted,
                      ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _PerformanceDonutPainter extends CustomPainter {
  const _PerformanceDonutPainter({
    required this.excellent,
    required this.good,
    required this.atRisk,
  });

  final double excellent;
  final double good;
  final double atRisk;

  @override
  void paint(Canvas canvas, Size size) {
    const strokeWidth = 22.0;
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (size.shortestSide - strokeWidth) / 2,
    );
    final values = [excellent, good, atRisk];
    final colors = [
      _AdminPalette.green,
      _AdminPalette.accent,
      _AdminPalette.rose,
    ];
    final total = values.fold<double>(0, (sum, value) => sum + value);
    final track = Paint()
      ..color = _AdminPalette.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawArc(rect, 0, 2 * 3.141592653589793, false, track);
    if (total <= 0) return;

    var startAngle = -3.141592653589793 / 2;
    for (var index = 0; index < values.length; index++) {
      final sweep = 2 * 3.141592653589793 * values[index] / total;
      final paint = Paint()
        ..color = colors[index]
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _PerformanceDonutPainter oldDelegate) =>
      excellent != oldDelegate.excellent ||
      good != oldDelegate.good ||
      atRisk != oldDelegate.atRisk;
}

class _TabHeading extends StatelessWidget {
  const _TabHeading({
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          runSpacing: 8,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    subtitle,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            ...actions,
          ],
        ),
      );
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.searchController,
    required this.status,
    required this.onStatusChanged,
    required this.onSearchChanged,
    this.atRiskOnly = false,
    this.onAtRiskChanged,
  });

  final TextEditingController searchController;
  final AccountStatus? status;
  final ValueChanged<AccountStatus?> onStatusChanged;
  final ValueChanged<String> onSearchChanged;
  final bool atRiskOnly;
  final ValueChanged<bool>? onAtRiskChanged;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          final availableWidth = constraints.maxWidth;
          final searchWidth = availableWidth < 280 ? availableWidth : 280.0;
          final statusWidth = availableWidth < 180 ? availableWidth : 180.0;
          return Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: searchWidth,
                child: TextField(
                  controller: searchController,
                  onChanged: onSearchChanged,
                  decoration: InputDecoration(
                    prefixIcon: const Icon(Icons.search),
                    labelText: context.tr('Name or username'),
                    suffixIcon: IconButton(
                      onPressed: () {
                        searchController.clear();
                        onSearchChanged('');
                      },
                      icon: const Icon(Icons.clear),
                      tooltip: context.tr('Clear search'),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: statusWidth,
                child: DropdownButtonFormField<AccountStatus?>(
                  initialValue: status,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: context.tr('Account status'),
                  ),
                  items: [
                    DropdownMenuItem<AccountStatus?>(
                      value: null,
                      child: Text(context.tr('All statuses')),
                    ),
                    ...AccountStatus.values.map(
                      (value) => DropdownMenuItem<AccountStatus?>(
                        value: value,
                        child: Text(_statusLabel(context, value)),
                      ),
                    ),
                  ],
                  onChanged: onStatusChanged,
                ),
              ),
              if (onAtRiskChanged != null)
                FilterChip(
                  label: Text(context.tr('At Risk')),
                  selected: atRiskOnly,
                  onSelected: onAtRiskChanged,
                  avatar: const Icon(Icons.warning_amber_rounded),
                ),
            ],
          );
        },
      );
}

class _UserCard extends StatelessWidget {
  const _UserCard({
    required this.user,
    required this.secondary,
    this.averageScore,
    this.atRiskThreshold = 50,
    this.canApprove = false,
    this.onApprove,
    this.onReject,
    this.onToggle,
    this.onEdit,
    this.onResetPassword,
    this.onDelete,
  });

  final AdminUser user;
  final String secondary;
  final double? averageScore;
  final int atRiskThreshold;
  final bool canApprove;
  final VoidCallback? onApprove;
  final VoidCallback? onReject;
  final VoidCallback? onToggle;
  final VoidCallback? onEdit;
  final VoidCallback? onResetPassword;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final actions = [
      if (canApprove)
        IconButton(
          tooltip: context.tr('Approve registration'),
          onPressed: onApprove,
          icon: const Icon(
            Icons.check_circle_outline,
            color: _AdminPalette.green,
          ),
        ),
      if (canApprove)
        IconButton(
          tooltip: context.tr('Reject registration'),
          onPressed: onReject,
          icon: const Icon(Icons.cancel_outlined, color: _AdminPalette.rose),
        ),
      if (onEdit != null)
        IconButton(
          tooltip: context.tr('Edit account'),
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
        ),
      if (onResetPassword != null)
        IconButton(
          tooltip: context.tr('Reset password'),
          onPressed: onResetPassword,
          icon: const Icon(Icons.password_outlined),
        ),
      if (onToggle != null)
        IconButton(
          tooltip: context.tr(
            user.isActive ? 'Deactivate account' : 'Activate account',
          ),
          onPressed: onToggle,
          icon: Icon(user.isActive
              ? Icons.pause_circle_outline
              : Icons.play_circle_outline),
        ),
      if (onDelete != null)
        IconButton(
          tooltip: context.tr('Delete account'),
          onPressed: onDelete,
          icon: const Icon(Icons.delete_outline),
        ),
    ];
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                    child: Text(user.fullName.characters.first.toUpperCase())),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.fullName,
                          style: Theme.of(context).textTheme.titleMedium),
                      Text('@${user.username} • $secondary'),
                      Text(user.email,
                          style: Theme.of(context).textTheme.bodySmall),
                      if (user.proofReference != null)
                        Text(
                          '${context.tr('Proof:')} ${user.proofReference}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      if (user.parentId != null)
                        Text(
                          '${context.tr('Parent ID:')} ${user.parentId}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          _StatusBadge(
                            label: _statusLabel(context, user.status),
                            color: _statusColor(user.status),
                          ),
                          Text(
                            user.school,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      if (user.mustChangePassword)
                        Text(context.tr(
                          'Must update password and recovery question at next sign-in',
                        )),
                      if (averageScore != null)
                        Text(
                          '${context.tr('Average score:')} '
                          '${averageScore!.toStringAsFixed(1)}%'
                          '${averageScore! < atRiskThreshold ? ' • ${context.tr('AT RISK')}' : ''}',
                          style: TextStyle(
                            color: averageScore! < atRiskThreshold
                                ? _AdminPalette.rose
                                : _AdminPalette.green,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
            if (actions.isNotEmpty)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Wrap(spacing: 0, children: actions),
              ),
          ],
        ),
      ),
    );
  }
}

class _TeacherFormResult {
  const _TeacherFormResult(
    this.fullName,
    this.username,
    this.email,
    this.password,
    this.department,
  );

  final String fullName;
  final String username;
  final String email;
  final String password;
  final String department;
}

class _TeacherFormDialog extends StatefulWidget {
  const _TeacherFormDialog();

  @override
  State<_TeacherFormDialog> createState() => _TeacherFormDialogState();
}

class _TeacherFormDialogState extends State<_TeacherFormDialog> {
  final _name = TextEditingController();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _department = 'Mathematics';

  @override
  void dispose() {
    _name.dispose();
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.tr('Create teacher account')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _field(_name, context.tr('Full name')),
              _field(_username, context.tr('Username')),
              _field(_email, context.tr('Email')),
              DropdownButtonFormField<String>(
                value: _department,
                decoration: InputDecoration(
                  labelText: context.tr('Assigned subject'),
                ),
                items: const [
                  'Mathematics',
                  'English',
                  'General Science',
                  'ሕብረተሰብ',
                  'Citizenship',
                  'አማርኛ',
                ]
                    .map((subject) => DropdownMenuItem(
                          value: subject,
                          child: Text(context.tr(subject)),
                        ))
                    .toList(),
                onChanged: (subject) {
                  if (subject != null) setState(() => _department = subject);
                },
              ),
              _field(
                  _password, context.tr('Temporary password (12+ characters)'),
                  obscure: true),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: _submit,
            child: Text(context.tr('Create account')),
          ),
        ],
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool obscure = false,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: TextField(
          controller: controller,
          obscureText: obscure,
          decoration: InputDecoration(labelText: label),
        ),
      );

  void _submit() {
    if (_name.text.trim().isEmpty ||
        _username.text.trim().length < 3 ||
        _password.text.length < 12 ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim())) {
      _showMessage(
        context,
        context.tr(
          'Provide a name, username, email, assigned subject, and 12-character temporary password.',
        ),
        isError: true,
      );
      return;
    }
    Navigator.pop(
      context,
      _TeacherFormResult(
        _name.text.trim(),
        _username.text.trim(),
        _email.text.trim(),
        _password.text,
        _department,
      ),
    );
  }
}

class _ScoreFormResult {
  const _ScoreFormResult(
    this.studentId,
    this.subject,
    this.assessment,
    this.score,
    this.maximumScore,
  );

  final String studentId;
  final String subject;
  final String assessment;
  final double score;
  final double maximumScore;
}

class _RecordScoreDialog extends StatefulWidget {
  const _RecordScoreDialog({required this.students});

  final List<AdminUser> students;

  @override
  State<_RecordScoreDialog> createState() => _RecordScoreDialogState();
}

class _RecordScoreDialogState extends State<_RecordScoreDialog> {
  final _subject = TextEditingController();
  final _assessment = TextEditingController();
  final _score = TextEditingController();
  final _maximum = TextEditingController(text: '100');
  String? _studentId;

  @override
  void dispose() {
    _subject.dispose();
    _assessment.dispose();
    _score.dispose();
    _maximum.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.tr('Record student score')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                isExpanded: true,
                initialValue: _studentId,
                decoration: InputDecoration(labelText: context.tr('Student')),
                items: widget.students
                    .map((student) => DropdownMenuItem(
                          value: student.id,
                          child: Text(
                            '${student.fullName} (@${student.username})',
                            maxLines: 2,
                            softWrap: true,
                          ),
                        ))
                    .toList(),
                onChanged: (value) => setState(() => _studentId = value),
              ),
              _field(_subject, context.tr('Subject')),
              _field(_assessment, context.tr('Assessment')),
              _field(_score, context.tr('Score')),
              _field(_maximum, context.tr('Maximum score')),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: _submit,
            child: Text(context.tr('Save score')),
          ),
        ],
      );

  Widget _field(TextEditingController controller, String label) => TextField(
        controller: controller,
        decoration: InputDecoration(labelText: label),
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
      );

  void _submit() {
    final score = double.tryParse(_score.text.trim());
    final maximum = double.tryParse(_maximum.text.trim());
    if (_studentId == null ||
        _subject.text.trim().isEmpty ||
        _assessment.text.trim().isEmpty ||
        score == null ||
        maximum == null ||
        maximum <= 0 ||
        score < 0 ||
        score > maximum) {
      _showMessage(
          context, context.tr('Enter a student and a valid score/maximum.'),
          isError: true);
      return;
    }
    Navigator.pop(
      context,
      _ScoreFormResult(
        _studentId!,
        _subject.text.trim(),
        _assessment.text.trim(),
        score,
        maximum,
      ),
    );
  }
}

Future<void> _editUser(
  BuildContext context,
  AdminProvider provider,
  AdminUser user,
) async {
  final name = TextEditingController(text: user.fullName);
  var selectedGrade = AppConstants.gradeLevel(user.gradeSection);
  final section =
      TextEditingController(text: _sectionFromGradeSection(user.gradeSection));
  final gender = TextEditingController(text: user.gender ?? '');
  final department = TextEditingController(text: user.department ?? '');
  final result = await showDialog<bool>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setDialogState) => AlertDialog(
        title: Text(
          '${context.tr('Edit')} ${context.tr(user.role.label)} '
          '${context.tr('account')}',
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: InputDecoration(
                  labelText: context.tr('Full name'),
                ),
              ),
              if (user.role == UserRole.student)
                DropdownButtonFormField<int>(
                  initialValue: selectedGrade,
                  decoration: InputDecoration(labelText: context.tr('Grade')),
                  items: AppConstants.gradeLevels
                      .map((grade) => DropdownMenuItem<int>(
                            value: grade,
                            child: Text(AppConstants.gradeLabel(grade)),
                          ))
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => selectedGrade = value);
                    }
                  },
                ),
              if (user.role == UserRole.student)
                TextField(
                  controller: section,
                  decoration: InputDecoration(
                    labelText: context.tr('Section (optional)'),
                  ),
                ),
              if (user.role == UserRole.student)
                TextField(
                  controller: gender,
                  decoration: InputDecoration(
                    labelText: context.tr('Gender (Female, Male, Other)'),
                  ),
                ),
              if (user.role == UserRole.teacher)
                TextField(
                  controller: department,
                  decoration: InputDecoration(
                    labelText: context.tr('Department'),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.tr('Save changes')),
          ),
        ],
      ),
    ),
  );
  if (result == true && context.mounted) {
    final gradeSection = _gradeSectionValue(
      AppConstants.gradeLabel(selectedGrade),
      section.text,
    );
    if (user.role == UserRole.student &&
        !_isValidAdminGradeSection(gradeSection)) {
      _showMessage(
        context,
        context.tr('Enter an official grade such as "Grade 8 / Section A".'),
        isError: true,
      );
    } else {
      await _perform(
        context,
        () => provider.updateUser(
          id: user.id,
          fullName: name.text.trim(),
          gradeSection: user.role == UserRole.student ? gradeSection : null,
          gender: user.role == UserRole.student && gender.text.trim().isNotEmpty
              ? gender.text.trim()
              : null,
          department:
              user.role == UserRole.teacher ? department.text.trim() : null,
        ),
        context.tr('Account updated.'),
      );
    }
  }
  name.dispose();
  section.dispose();
  gender.dispose();
  department.dispose();
}

Future<void> _resetPassword(
  BuildContext context,
  AdminProvider provider,
  AdminUser user,
) async {
  final newPassword = await showDialog<String>(
    context: context,
    builder: (_) => _PasswordResetDialog(user: user),
  );
  if (newPassword == null || !context.mounted) return;
  await _perform(
    context,
    () => provider.resetPassword(user.id, newPassword),
    context.tr('Password reset; active sessions were revoked.'),
  );
}

class _PasswordResetDialog extends StatefulWidget {
  const _PasswordResetDialog({required this.user});

  final AdminUser user;

  @override
  State<_PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<_PasswordResetDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(
          '${context.tr('Reset password for')} ${widget.user.fullName}',
        ),
        content: TextField(
          controller: _password,
          obscureText: true,
          decoration: InputDecoration(
            labelText: context.tr('New temporary password'),
            helperText: context.tr('Use at least 12 characters.'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: () {
              if (_password.text.length < 12) {
                _showMessage(
                  context,
                  context.tr(
                    'The temporary password must be at least 12 characters.',
                  ),
                  isError: true,
                );
                return;
              }
              Navigator.pop(context, _password.text);
            },
            child: Text(context.tr('Reset password')),
          ),
        ],
      );
}

class _EmptyState extends StatelessWidget {
  const _EmptyState(
    this.message, {
    this.actionLabel,
    this.onAction,
  });

  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              if (onAction != null && actionLabel != null) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: onAction,
                  icon: const Icon(Icons.filter_alt_off_outlined),
                  label: Text(actionLabel!),
                ),
              ],
            ],
          ),
        ),
      );
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: color,
                fontWeight: FontWeight.w700,
              ),
        ),
      );
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off, size: 42),
              const SizedBox(height: 10),
              Text(context.tr('Analytics could not be loaded.')),
              const SizedBox(height: 10),
              FilledButton(
                onPressed: onRetry,
                child: Text(context.tr('Retry')),
              ),
            ],
          ),
        ),
      );
}

String _statusLabel(BuildContext context, AccountStatus status) =>
    switch (status) {
      AccountStatus.pending => context.tr('Pending'),
      AccountStatus.active => context.tr('Active'),
      AccountStatus.suspended => context.tr('Suspended'),
    };

bool _isValidAdminGradeSection(String value) =>
    AppConstants.isGradeSection(value);

String _sectionFromGradeSection(String? value) =>
    RegExp(r'\bsection\s+([a-z0-9]+)', caseSensitive: false)
        .firstMatch(value ?? '')
        ?.group(1) ??
    '';

String _gradeSectionValue(String grade, String section) {
  final normalizedSection = section.trim();
  return normalizedSection.isEmpty
      ? grade
      : '$grade / Section $normalizedSection';
}

Color _statusColor(AccountStatus status) => switch (status) {
      AccountStatus.pending => _AdminPalette.amber,
      AccountStatus.active => _AdminPalette.green,
      AccountStatus.suspended => _AdminPalette.rose,
    };

String _studentsCsv(
  BuildContext context,
  List<AdminUser> students,
  List<AdminScore> scores,
) {
  final rows = <List<String>>[
    [
      context.tr('Full name'),
      context.tr('Username'),
      context.tr('Section'),
      context.tr('Gender'),
      context.tr('Average score (%)'),
      context.tr('Status')
    ],
  ];
  for (final student in students) {
    final studentScores =
        scores.where((score) => score.studentUserId == student.id).toList();
    final average = studentScores.isEmpty
        ? ''
        : (studentScores
                    .map((score) => score.percentage)
                    .reduce((left, right) => left + right) /
                studentScores.length)
            .toStringAsFixed(1);
    rows.add([
      student.fullName,
      student.username,
      student.gradeSection ?? '',
      student.gender ?? '',
      average,
      _statusLabel(context, student.status),
    ]);
  }
  return rows.map((row) => row.map(_csvCell).join(',')).join('\r\n');
}

String _csvCell(String value) => '"${value.replaceAll('"', '""')}"';

Future<void> _perform(
  BuildContext context,
  Future<void> Function() action,
  String success,
) async {
  try {
    await action();
    if (context.mounted) _showMessage(context, success);
  } catch (error) {
    if (context.mounted) _showMessage(context, error.toString(), isError: true);
  }
}

Future<void> _confirmAndRun(
  BuildContext context, {
  required String title,
  required String message,
  required Future<void> Function() action,
  required String success,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.tr('Cancel')),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: Text(context.tr('Confirm')),
        ),
      ],
    ),
  );
  if (confirmed == true && context.mounted) {
    await _perform(context, action, success);
  }
}

void _showMessage(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ),
    );
}

class _RegionalResultsTab extends StatefulWidget {
  const _RegionalResultsTab();

  @override
  State<_RegionalResultsTab> createState() => _RegionalResultsTabState();
}

class _RegionalResultsTabState extends State<_RegionalResultsTab> {
  final _sectionController = TextEditingController();
  String? _year;
  String? _subject;
  String? _status = 'pending';
  Set<String> _selected = {};
  late Future<List<AdminRegionalResult>> _results;

  @override
  void initState() {
    super.initState();
    _results = Future.value(const []);
    WidgetsBinding.instance.addPostFrameCallback((_) => _reload());
  }

  @override
  void dispose() {
    _sectionController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    if (!mounted) return;
    final provider = context.read<AdminProvider>();
    setState(() {
      _selected = {};
      _results = provider.canManageRegionalResults
          ? provider.loadRegionalResults(
              examYear: _year,
              subject: _subject,
              section: _sectionController.text.trim(),
              status: _status,
            )
          : Future.value(const <AdminRegionalResult>[]);
    });
  }

  Future<void> _publish({bool all = false}) async {
    final provider = context.read<AdminProvider>();
    if (!provider.canManageRegionalResults) return;
    final noPendingMessage = context.tr('No pending results to publish.');
    final successMessage = context.tr('Official results published.');
    List<String> pendingIds;
    try {
      pendingIds = all
          ? (await _results)
              .where((row) => row.status.toLowerCase() == 'pending')
              .map((row) => row.id)
              .where((id) => id.isNotEmpty)
              .toList(growable: false)
          : _selected.toList(growable: false);
    } catch (error) {
      if (!mounted) return;
      _showMessage(context, error.toString(), isError: true);
      return;
    }
    if (!mounted) return;
    if (pendingIds.isEmpty) {
      _showMessage(context, noPendingMessage);
      return;
    }
    await _perform(
      context,
      () => provider.publishRegionalResults(
        ids: pendingIds,
      ),
      successMessage,
    );
    if (mounted) await _reload();
  }

  Future<void> _manualEntry() async {
    final row = await showDialog<Map<String, Object?>>(
      context: context,
      builder: (_) => const _RegionalResultEntryDialog(),
    );
    if (row == null || !mounted) return;
    if (!context.read<AdminProvider>().canManageRegionalResults) return;
    await _uploadRows([row]);
  }

  Future<void> _uploadCsv() async {
    if (!context.read<AdminProvider>().canManageRegionalResults) return;
    try {
      final file = await pickCsvFile();
      if (file == null || !mounted) return;
      final rows = _parseRegionalResultsCsv(file.contents);
      await _uploadRows(rows);
    } catch (error) {
      if (mounted) {
        _showMessage(context, _regionalCsvError(context, error), isError: true);
      }
    }
  }

  Future<void> _uploadRows(List<Map<String, Object?>> rows) async {
    final provider = context.read<AdminProvider>();
    if (!provider.canManageRegionalResults) return;
    await _perform(
      context,
      () => provider.uploadRegionalResults(rows),
      context.tr('Official result rows uploaded.'),
    );
    if (mounted) await _reload();
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            context.tr('Admin Exam Results / የፈተና ውጤቶች'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 4),
          Text(context.tr('Grade 8 only • Official Regional Exam results')),
          if (!context.watch<AdminProvider>().canManageRegionalResults)
            Card(
              child: ListTile(
                leading: const Icon(Icons.info_outline),
                title: Text(context.tr(
                  'Official results require a connected administrator session.',
                )),
              ),
            ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String?>(
                  value: _year,
                  decoration:
                      InputDecoration(labelText: context.tr('Exam year')),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(context.tr('All years')),
                    ),
                    for (final year in saamepRegionalExamYears)
                      DropdownMenuItem<String?>(
                        value: year,
                        child:
                            Text(AppLocalizations.of(context).examYear(year)),
                      ),
                  ],
                  onChanged: (value) => setState(() => _year = value),
                ),
              ),
              SizedBox(
                width: 220,
                child: DropdownButtonFormField<String?>(
                  value: _subject,
                  decoration: InputDecoration(labelText: context.tr('Subject')),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(context.tr('All subjects')),
                    ),
                    for (final subject in saamepGrade8Subjects)
                      DropdownMenuItem<String?>(
                        value: subject,
                        child: Text(context.localizedSubject(subject)),
                      ),
                  ],
                  onChanged: (value) => setState(() => _subject = value),
                ),
              ),
              SizedBox(
                width: 170,
                child: DropdownButtonFormField<String?>(
                  value: _status,
                  decoration: InputDecoration(labelText: context.tr('Status')),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(context.tr('All statuses')),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'pending',
                      child: Text(context.tr('Pending')),
                    ),
                    DropdownMenuItem<String?>(
                      value: 'published',
                      child: Text(context.tr('Published')),
                    ),
                  ],
                  onChanged: (value) => setState(() => _status = value),
                ),
              ),
              SizedBox(
                width: 170,
                child: TextField(
                  controller: _sectionController,
                  decoration: InputDecoration(
                    labelText: context.tr('Section'),
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _reload(),
                ),
              ),
              FilledButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.filter_alt_outlined),
                label: Text(context.tr('Apply filters')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                key: const ValueKey('regional-results-publish-selected'),
                onPressed: _selected.isEmpty ||
                        !context.watch<AdminProvider>().canManageRegionalResults
                    ? null
                    : () => _publish(),
                icon: const Icon(Icons.publish),
                label: Text(context.tr('Publish selected')),
              ),
              OutlinedButton.icon(
                key: const ValueKey('regional-results-publish-all'),
                onPressed:
                    !context.watch<AdminProvider>().canManageRegionalResults
                        ? null
                        : () => _publish(all: true),
                icon: const Icon(Icons.publish_outlined),
                label: Text(context.tr('Publish all matching')),
              ),
              OutlinedButton.icon(
                onPressed:
                    !context.watch<AdminProvider>().canManageRegionalResults
                        ? null
                        : _manualEntry,
                icon: const Icon(Icons.edit_note),
                label: Text(context.tr('Manual entry')),
              ),
              OutlinedButton.icon(
                onPressed:
                    !context.watch<AdminProvider>().canManageRegionalResults
                        ? null
                        : _uploadCsv,
                icon: const Icon(Icons.upload_file),
                label: Text(context.tr('Upload CSV')),
              ),
            ],
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<AdminRegionalResult>>(
            future: _results,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(28),
                    child: CircularProgressIndicator(),
                  ),
                );
              }
              if (snapshot.hasError) {
                return Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      '${context.tr('Could not load official results:')} '
                      '${snapshot.error}',
                    ),
                  ),
                );
              }
              final rows = snapshot.data ?? const <AdminRegionalResult>[];
              final pendingCount = rows
                  .where((row) => row.status.toLowerCase() == 'pending')
                  .length;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${context.tr('Pending queue')}: $pendingCount • '
                    '${context.tr('Results')}: ${rows.length}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (rows.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Text(context
                          .tr('No regional results match these filters.')),
                    ),
                  for (final row in rows)
                    Card(
                      child: CheckboxListTile(
                        value: _selected.contains(row.id),
                        onChanged: row.id.isEmpty ||
                                row.status.toLowerCase() != 'pending'
                            ? null
                            : (checked) => setState(() {
                                  if (checked == true) {
                                    _selected.add(row.id);
                                  } else {
                                    _selected.remove(row.id);
                                  }
                                }),
                        title: Text(
                          '${row.studentName.isEmpty ? row.studentUsername : row.studentName}'
                          '${row.rollNo.isEmpty ? '' : ' • ${row.rollNo}'}',
                        ),
                        subtitle: Text(
                          '${context.localizedSubject(row.subject)} • '
                          '${AppLocalizations.of(context).examYear(row.examYear)} • '
                          '${row.section} • ${context.tr(row.status.toLowerCase() == 'pending' ? 'Pending' : 'Published')}'
                          '${row.status.toLowerCase() == 'published' ? ' • ${row.score.toStringAsFixed(0)}/${row.totalQuestions.toStringAsFixed(0)} (${row.percentage.toStringAsFixed(1)}%)' : ''}',
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      );
}

String _regionalCsvError(BuildContext context, Object error) {
  final message = error
      .toString()
      .replaceFirst('FormatException: ', '')
      .replaceFirst('UnsupportedError: ', '');
  return context.tr(message);
}

class _RegionalResultEntryDialog extends StatefulWidget {
  const _RegionalResultEntryDialog();

  @override
  State<_RegionalResultEntryDialog> createState() =>
      _RegionalResultEntryDialogState();
}

class _RegionalResultEntryDialogState
    extends State<_RegionalResultEntryDialog> {
  final _username = TextEditingController();
  final _rollNo = TextEditingController();
  final _score = TextEditingController();
  final _total = TextEditingController(text: '100');
  String _year = saamepRegionalExamYears.last;
  String _subject = saamepGrade8Subjects.first;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _rollNo.dispose();
    _score.dispose();
    _total.dispose();
    super.dispose();
  }

  void _save() {
    final score = double.tryParse(_score.text.trim());
    final total = double.tryParse(_total.text.trim());
    if ((_username.text.trim().isEmpty && _rollNo.text.trim().isEmpty) ||
        score == null ||
        total == null ||
        score.truncateToDouble() != score ||
        total.truncateToDouble() != total ||
        score < 0 ||
        total <= 0 ||
        total > 1000 ||
        score > total) {
      setState(() => _error = context.tr(
            'Enter a student username or roll number and a valid score/total.',
          ));
      return;
    }
    Navigator.pop(context, <String, Object?>{
      if (_username.text.trim().isNotEmpty)
        'student_username': _username.text.trim(),
      if (_rollNo.text.trim().isNotEmpty) 'roll_no': _rollNo.text.trim(),
      'subject': _subject,
      'score': score,
      'total_questions': total,
      'exam_year': _year,
      'grade': 8,
    });
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.tr('Official result manual entry')),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _username,
                decoration: InputDecoration(
                  labelText: context.tr('Student username'),
                ),
              ),
              TextField(
                controller: _rollNo,
                decoration:
                    InputDecoration(labelText: context.tr('Roll number')),
              ),
              DropdownButtonFormField<String>(
                value: _year,
                decoration: InputDecoration(labelText: context.tr('Exam year')),
                items: [
                  for (final year in saamepRegionalExamYears)
                    DropdownMenuItem(
                      value: year,
                      child: Text(AppLocalizations.of(context).examYear(year)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _year = value);
                },
              ),
              DropdownButtonFormField<String>(
                value: _subject,
                decoration: InputDecoration(labelText: context.tr('Subject')),
                items: [
                  for (final subject in saamepGrade8Subjects)
                    DropdownMenuItem(
                      value: subject,
                      child: Text(context.localizedSubject(subject)),
                    ),
                ],
                onChanged: (value) {
                  if (value != null) setState(() => _subject = value);
                },
              ),
              TextField(
                controller: _score,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: context.tr('Score')),
              ),
              TextField(
                controller: _total,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: context.tr('Total questions / marks'),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Cancel')),
          ),
          FilledButton(
            onPressed: _save,
            child: Text(context.tr('Upload result')),
          ),
        ],
      );
}

List<Map<String, Object?>> _parseRegionalResultsCsv(String contents) {
  final lines = _csvRows(contents);
  if (lines.length < 2) throw const FormatException('CSV has no result rows.');
  final headers =
      lines.first.map((value) => value.trim().toLowerCase()).toList();
  final index = <String, int>{
    for (var i = 0; i < headers.length; i++) headers[i]: i
  };
  int requiredColumn(List<String> aliases) {
    for (final alias in aliases) {
      final column = index[alias];
      if (column != null) return column;
    }
    throw FormatException('CSV is missing ${aliases.first}.');
  }

  final subjectColumn = requiredColumn(['subject']);
  final scoreColumn = requiredColumn(['score']);
  final totalColumn =
      requiredColumn(['total_questions', 'total questions', 'total']);
  final yearColumn = requiredColumn(['exam_year', 'exam year', 'year']);
  final usernameColumn = index['student_username'] ?? index['student username'];
  final rollColumn = index['roll_no'] ?? index['roll number'];
  if (usernameColumn == null && rollColumn == null) {
    throw const FormatException('CSV needs student_username or roll_no.');
  }
  String cell(List<String> row, int? column) =>
      column == null || column >= row.length ? '' : row[column].trim();
  final results = <Map<String, Object?>>[];
  for (final line in lines.skip(1)) {
    if (line.every((value) => value.trim().isEmpty)) continue;
    final subject = canonicalSaamepSubject(cell(line, subjectColumn));
    final year = cell(line, yearColumn).replaceAll('ዓ.ም.', 'E.C.');
    final score = double.tryParse(cell(line, scoreColumn));
    final total = double.tryParse(cell(line, totalColumn));
    final username = cell(line, usernameColumn);
    final roll = cell(line, rollColumn);
    if (!saamepGrade8Subjects.contains(subject) ||
        !saamepRegionalExamYears.contains(year) ||
        (username.isEmpty && roll.isEmpty) ||
        score == null ||
        total == null ||
        score.truncateToDouble() != score ||
        total.truncateToDouble() != total ||
        score < 0 ||
        total <= 0 ||
        total > 1000 ||
        score > total) {
      throw const FormatException(
        'CSV contains an invalid student, subject, score, or exam year.',
      );
    }
    results.add({
      if (username.isNotEmpty) 'student_username': username,
      if (roll.isNotEmpty) 'roll_no': roll,
      'subject': subject,
      'score': score,
      'total_questions': total,
      'exam_year': year,
      'grade': 8,
    });
  }
  if (results.isEmpty) throw const FormatException('CSV has no result rows.');
  return results;
}

List<List<String>> _csvRows(String contents) {
  final rows = <List<String>>[];
  var row = <String>[];
  final cell = StringBuffer();
  var quoted = false;
  for (var i = 0; i < contents.length; i++) {
    final char = contents[i];
    if (char == '"') {
      if (quoted && i + 1 < contents.length && contents[i + 1] == '"') {
        cell.write('"');
        i++;
      } else {
        quoted = !quoted;
      }
    } else if (char == ',' && !quoted) {
      row.add(cell.toString());
      cell.clear();
    } else if ((char == '\n' || char == '\r') && !quoted) {
      if (char == '\r' && i + 1 < contents.length && contents[i + 1] == '\n') {
        i++;
      }
      row.add(cell.toString());
      rows.add(row);
      row = <String>[];
      cell.clear();
    } else {
      cell.write(char);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString());
    rows.add(row);
  }
  return rows;
}
