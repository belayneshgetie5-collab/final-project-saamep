import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show FontFeature;

import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';
import 'exam_navigation_modal.dart';

class ExamQuestionDisplay {
  const ExamQuestionDisplay({
    required this.prompt,
    required this.options,
  });

  final String prompt;
  final List<String> options;
}

class ExamTakingScreen<T> extends StatefulWidget {
  const ExamTakingScreen({
    super.key,
    required this.title,
    required this.questions,
    required this.durationMinutes,
    required this.onSubmit,
    this.fullScreen = false,
  });

  final String title;
  final List<ExamQuestionDisplay> questions;
  final int durationMinutes;
  final Future<T> Function(List<int> answers) onSubmit;
  final bool fullScreen;

  @override
  State<ExamTakingScreen<T>> createState() => _ExamTakingScreenState<T>();
}

class _ExamTakingScreenState<T> extends State<ExamTakingScreen<T>> {
  late final List<int> _answers;
  late int _secondsRemaining;
  int _currentQuestionIndex = 0;
  Timer? _timer;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _answers = List<int>.filled(widget.questions.length, -1);
    _secondsRemaining = widget.durationMinutes * 60;
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_secondsRemaining <= 1) {
        setState(() => _secondsRemaining = 0);
        unawaited(_submit());
      } else {
        setState(() => _secondsRemaining--);
      }
    });
  }

  Future<void> _leave() async {
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Leave exam?')),
        content: Text(context.tr('Progress will not be submitted.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.tr('Stay')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.tr('Leave exam')),
          ),
        ],
      ),
    );
    if (shouldLeave == true && mounted) Navigator.pop(context);
  }

  Future<void> _confirmSubmit() async {
    if (_submitting) return;
    final answered = _answers.where((answer) => answer >= 0).length;
    final unanswered = _answers.length - answered;
    final shouldSubmit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(context.tr('Submit exam?')),
        content: Text(
          '$answered ${context.tr('questions answered')} • '
          '$unanswered ${context.tr('unanswered')}.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.tr('Review questions')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.tr('Submit Exam')),
          ),
        ],
      ),
    );
    if (shouldSubmit == true) await _submit();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    _timer?.cancel();
    try {
      final result = await widget.onSubmit(List.unmodifiable(_answers));
      if (mounted) Navigator.pop(context, result);
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.tr(error.toString()))),
      );
      if (_secondsRemaining > 0) _startTimer();
    }
  }

  Future<void> _showNavigation() {
    return showDialog<void>(
      context: context,
      builder: (_) => ExamNavigationModal(
        questionCount: widget.questions.length,
        answeredQuestions: _answers.map((answer) => answer >= 0).toList(),
        currentQuestionIndex: _currentQuestionIndex,
        onQuestionSelected: (index) {
          if (!_submitting) setState(() => _currentQuestionIndex = index);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.questions.isEmpty) {
      return AlertDialog(
        title: Text(context.tr('Exam unavailable')),
        content: Text(context.tr('This exam has no questions yet.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.tr('Close')),
          ),
        ],
      );
    }
    final question = widget.questions[_currentQuestionIndex];
    final answeredCount = _answers.where((answer) => answer >= 0).length;
    final primary = Theme.of(context).colorScheme.primary;
    final isLastQuestion = _currentQuestionIndex == widget.questions.length - 1;
    final minutes = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (_secondsRemaining % 60).toString().padLeft(2, '0');

    final content = Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 10),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('exam-leave-button'),
                    tooltip: context.tr('Leave exam'),
                    onPressed: _submitting ? null : _leave,
                    icon: const Icon(Icons.close),
                  ),
                  Expanded(
                    child: Text(
                      '${context.tr('Question')} '
                      '${_currentQuestionIndex + 1} ${context.tr('of')} '
                      '${widget.questions.length}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Text(
                    '$minutes:$seconds',
                    key: const ValueKey('exam-countdown'),
                    style: TextStyle(
                      color: _secondsRemaining < 60
                          ? Theme.of(context).colorScheme.error
                          : primary,
                      fontFamily: 'monospace',
                      fontFeatures: const [FontFeature.tabularFigures()],
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              LinearProgressIndicator(
                key: const ValueKey('exam-answer-progress'),
                value: answeredCount / widget.questions.length,
                minHeight: 3,
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  widget.title,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 14),
                Text(
                  question.prompt,
                  key: const ValueKey('exam-question-prompt'),
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        height: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 20),
                for (var index = 0; index < question.options.length; index++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ExamOptionTile(
                      key: ValueKey(
                        'exam-option-$_currentQuestionIndex-$index',
                      ),
                      text: question.options[index],
                      selected: _answers[_currentQuestionIndex] == index,
                      onTap: _submitting
                          ? null
                          : () => setState(
                                () => _answers[_currentQuestionIndex] = index,
                              ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: EdgeInsets.fromLTRB(
            12,
            8,
            12,
            72,
          ),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              TextButton(
                key: const ValueKey('exam-previous-button'),
                onPressed: _submitting || _currentQuestionIndex == 0
                    ? null
                    : () => setState(() => _currentQuestionIndex--),
                child: Text(context.tr('Previous')),
              ),
              FilledButton(
                key: const ValueKey('exam-next-or-submit-button'),
                onPressed: _submitting
                    ? null
                    : isLastQuestion
                        ? _confirmSubmit
                        : () => setState(() => _currentQuestionIndex++),
                child: Text(
                  context.tr(isLastQuestion ? 'Submit Exam' : 'Next'),
                ),
              ),
              TextButton(
                key: const ValueKey('exam-submit-button'),
                onPressed: _submitting ? null : _confirmSubmit,
                child: Text(context.tr('Submit')),
              ),
            ],
          ),
        ),
      ],
    );
    if (widget.fullScreen) {
      final screenSize = MediaQuery.sizeOf(context);
      final safePadding = MediaQuery.paddingOf(context).vertical;
      return Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        floatingActionButton: _navigationButton(),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 720),
              child: SizedBox(
                width: math.min(720, screenSize.width).toDouble(),
                height: screenSize.height - safePadding,
                child: content,
              ),
            ),
          ),
        ),
      );
    }
    return Dialog(
      insetPadding: const EdgeInsets.all(12),
      child: SizedBox(
        width: math.min(720, MediaQuery.sizeOf(context).width - 24).toDouble(),
        height:
            math.min(760, MediaQuery.sizeOf(context).height - 24).toDouble(),
        child: Stack(
          children: [
            Positioned.fill(child: content),
            Positioned(
              right: 16,
              bottom: 16,
              child: _navigationButton(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _navigationButton() => ExamNavigationButton(
        onPressed: _submitting ? null : _showNavigation,
      );
}

class _ExamOptionTile extends StatelessWidget {
  const _ExamOptionTile({
    super.key,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  final String text;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? primary.withValues(alpha: .08) : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            constraints: const BoxConstraints(minHeight: 58),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected
                    ? primary
                    : Theme.of(context).colorScheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            child: Row(
              children: [
                Expanded(child: Text(text)),
                const SizedBox(width: 12),
                Icon(
                  selected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  color: selected
                      ? primary
                      : Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
