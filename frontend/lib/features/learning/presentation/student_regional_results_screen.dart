import 'package:flutter/material.dart';

import '../../../core/learning/grade8_subjects.dart';
import '../../../core/localization/app_localizations.dart';
import '../domain/regional_results.dart';
import 'providers/learning_provider.dart';

class StudentRegionalResultsScreen extends StatefulWidget {
  const StudentRegionalResultsScreen({
    super.key,
    required this.provider,
    required this.studentGrade,
    this.studentFullName = '',
    this.studentUsername = '',
    this.studentSchool = '',
    this.studentGradeSection = '',
  });

  final LearningProvider provider;
  final int? studentGrade;
  final String studentFullName;
  final String studentUsername;
  final String studentSchool;
  final String studentGradeSection;

  @override
  State<StudentRegionalResultsScreen> createState() =>
      _StudentRegionalResultsScreenState();
}

class _StudentRegionalResultsScreenState
    extends State<StudentRegionalResultsScreen> {
  late Future<StudentRegionalResults> _results;
  String _year = saamepRegionalExamYears.last;

  @override
  void initState() {
    super.initState();
    _results = widget.provider.loadStudentRegionalResults();
  }

  void _reload() {
    setState(() => _results = widget.provider.loadStudentRegionalResults());
  }

  @override
  Widget build(BuildContext context) {
    if (widget.studentGrade != 8) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(context.tr('Official Regional Results are for Grade 8.')),
        ),
      );
    }
    return FutureBuilder<StudentRegionalResults>(
      future: _results,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _ResultsHeading(onRefresh: _reload),
              _ResultsError(
                message: '${context.tr('Could not load official results:')} '
                    '${snapshot.error}',
                onRetry: _reload,
              ),
            ],
          );
        }
        final results = snapshot.data ?? const StudentRegionalResults();
        final published = results.forYear(_year);
        final overallAverage = results.averageForYear(_year);
        final isPromoted = overallAverage != null && overallAverage >= 50;
        final pending = results.pending
            .where((item) => item.examYear == _year)
            .toList(growable: false);
        final bySubject = {
          for (final result in published) result.subject: result,
        };
        return ListView(
          key: const ValueKey('student-regional-results-view'),
          padding: const EdgeInsets.all(20),
          children: [
            _ResultsHeading(onRefresh: _reload),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _IdentityValue(
                      label: context.tr('Student'),
                      value: results.fullName.isNotEmpty
                          ? results.fullName
                          : widget.studentFullName.isNotEmpty
                              ? widget.studentFullName
                              : results.username.isNotEmpty
                                  ? results.username
                                  : widget.studentUsername,
                    ),
                    if (results.username.isNotEmpty ||
                        widget.studentUsername.isNotEmpty)
                      _IdentityValue(
                        label: context.tr('Username'),
                        value:
                            '@${results.username.isNotEmpty ? results.username : widget.studentUsername}',
                      ),
                    if (results.rollNo.isNotEmpty)
                      _IdentityValue(
                        label: context.tr('Roll number'),
                        value: results.rollNo,
                      ),
                    if (results.school.isNotEmpty ||
                        widget.studentSchool.isNotEmpty)
                      _IdentityValue(
                        label: context.tr('School'),
                        value: results.school.isNotEmpty
                            ? results.school
                            : widget.studentSchool,
                      ),
                    _IdentityValue(
                      label: context.tr('Grade / Section'),
                      value: results.section.isNotEmpty
                          ? 'Grade 8 • ${results.section}'
                          : widget.studentGradeSection.isEmpty
                              ? 'Grade 8'
                              : widget.studentGradeSection,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const ValueKey('regional-results-year'),
              value: _year,
              decoration: InputDecoration(labelText: context.tr('Exam year')),
              items: [
                for (final year in saamepRegionalExamYears)
                  DropdownMenuItem(
                    value: year,
                    child: Text(AppLocalizations.of(context).examYear(year)),
                  ),
              ],
              onChanged: (year) {
                if (year != null) setState(() => _year = year);
              },
            ),
            const SizedBox(height: 12),
            if (published.isNotEmpty)
              Card(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: ListTile(
                  leading: const Icon(Icons.functions),
                  title: Text(context.tr('Overall Average')),
                  trailing: Text(
                    '${overallAverage!.toStringAsFixed(1)}%',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
              ),
            if (published.isNotEmpty)
              Card(
                child: ListTile(
                  leading: Icon(
                    isPromoted
                        ? Icons.verified_outlined
                        : Icons.support_agent_outlined,
                    color: isPromoted
                        ? Colors.green.shade700
                        : Theme.of(context).colorScheme.error,
                  ),
                  title: Text(context.tr('Overall status')),
                  trailing: DecoratedBox(
                    decoration: BoxDecoration(
                      color: isPromoted
                          ? Colors.green.shade50
                          : Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Text(
                        context.tr(
                          isPromoted ? 'Promoted / Passed' : 'Needs Support',
                        ),
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: isPromoted
                              ? Colors.green.shade800
                              : Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            _ResultsSectionTitle(
              title: context.tr('Official subject results'),
              subtitle: context.tr('Grade 8 • six canonical subjects'),
            ),
            for (final subject in saamepGrade8Subjects)
              _SubjectResultCard(
                subject: subject,
                result: bySubject[subject],
              ),
            if (pending.isNotEmpty) ...[
              const SizedBox(height: 12),
              _ResultsSectionTitle(
                title: context.tr('Pending official results'),
                subtitle: context.tr(
                  'Your answers are recorded; scores appear after publication.',
                ),
              ),
              for (final subject in saamepGrade8Subjects)
                for (final item in pending.where(
                  (entry) => entry.subject == subject,
                ))
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.hourglass_top),
                      title: Text(context.localizedSubject(item.subject)),
                      subtitle: Text(
                        '${AppLocalizations.of(context).examYear(item.examYear)} • '
                        '${item.submittedAt == null ? context.tr('Date unavailable') : _dateLabel(item.submittedAt!)}',
                      ),
                      trailing: Text(context.tr('Pending')),
                    ),
                  ),
            ],
            if (published.isEmpty && pending.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(context.tr(
                    'No official results or pending submissions for this year.',
                  )),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ResultsHeading extends StatelessWidget {
  const _ResultsHeading({required this.onRefresh});

  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.tr('Results'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                Text(context.tr('Published Grade 8 Official Regional Results')),
              ],
            ),
          ),
          IconButton(
            tooltip: context.tr('Refresh results'),
            onPressed: onRefresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      );
}

class _IdentityValue extends StatelessWidget {
  const _IdentityValue({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: '$label: ',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              TextSpan(text: value),
            ],
          ),
        ),
      );
}

class _ResultsSectionTitle extends StatelessWidget {
  const _ResultsSectionTitle({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            Text(subtitle),
          ],
        ),
      );
}

class _SubjectResultCard extends StatelessWidget {
  const _SubjectResultCard({required this.subject, required this.result});

  final String subject;
  final PublishedRegionalResult? result;

  @override
  Widget build(BuildContext context) => Card(
        child: ListTile(
          leading: const Icon(Icons.menu_book_outlined),
          title: Text(context.localizedSubject(subject)),
          subtitle: Text(
            result == null
                ? context.tr('No published result')
                : '${result!.score.toStringAsFixed(0)}/'
                    '${result!.totalQuestions.toStringAsFixed(0)} • '
                    '${context.tr('Published')}',
          ),
          trailing: result == null
              ? null
              : Text(
                  '${result!.percentage.toStringAsFixed(1)}%',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
        ),
      );
}

class _ResultsError extends StatelessWidget {
  const _ResultsError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(message),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: Text(context.tr('Retry')),
              ),
            ],
          ),
        ),
      );
}

String _dateLabel(DateTime date) => '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

class SealedRegionalExamReceipt extends StatelessWidget {
  const SealedRegionalExamReceipt({super.key, required this.onReturn});

  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) => AlertDialog(
        key: const ValueKey('regional-exam-sealed-receipt'),
        icon: const Icon(Icons.lock_outline),
        title: Text(context.tr('Regional Exam Submitted & Sealed')),
        content: Text(context.tr(
          'Your answers are securely recorded. Check your Results section once the Administrator publishes official results.',
        )),
        actions: [
          FilledButton(
            key: const ValueKey('regional-exam-return-action'),
            onPressed: onReturn,
            child: Text(context.tr('Return to dashboard')),
          ),
        ],
      );
}
