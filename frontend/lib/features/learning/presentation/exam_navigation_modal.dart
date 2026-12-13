import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/localization/app_localizations.dart';

class ExamNavigationModal extends StatelessWidget {
  const ExamNavigationModal({
    super.key,
    required this.questionCount,
    required this.answeredQuestions,
    required this.currentQuestionIndex,
    required this.onQuestionSelected,
  });

  static const _blue = Color(0xFF1D63ED);
  static const _green = Color(0xFF10B981);
  static const _greenFill = Color(0xFFE8F7F1);
  static const _unansweredBorder = Color(0xFFE2E8F0);

  final int questionCount;
  final List<bool> answeredQuestions;
  final int currentQuestionIndex;
  final ValueChanged<int> onQuestionSelected;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = math.min(560, size.width - 32).toDouble();
    final height = math.min(620, size.height - 48).toDouble();
    final answeredCount =
        answeredQuestions.where((answered) => answered).length;
    final localizations = AppLocalizations.of(context);
    final answeredSummary = localizations.isAmharic
        ? 'ከ $questionCount ውስጥ $answeredCount ተመልሷል'
        : '$answeredCount of $questionCount answered';

    return Dialog(
      key: const ValueKey('exam-navigation-modal'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: 560, maxHeight: height),
        child: SizedBox(
          width: width,
          height: height,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            context.tr('Exam Navigation'),
                            key: const ValueKey('exam-navigation-heading'),
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  color: const Color(0xFF0F172A),
                                  fontWeight: FontWeight.w800,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            answeredSummary,
                            key: const ValueKey(
                                'exam-navigation-answered-count'),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: const Color(0xFF64748B),
                                    ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const ValueKey('exam-navigation-close'),
                      tooltip: context.tr('Close navigation'),
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(height: 20, color: Color(0xFFE2E8F0)),
                Expanded(
                  child: Scrollbar(
                    thumbVisibility: true,
                    child: GridView.builder(
                      key: const ValueKey('exam-navigation-question-grid'),
                      primary: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 2,
                        vertical: 4,
                      ),
                      itemCount: questionCount,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 6,
                        crossAxisSpacing: 8,
                        mainAxisSpacing: 8,
                        childAspectRatio: 1.85,
                      ),
                      itemBuilder: (context, index) {
                        final isCurrent = index == currentQuestionIndex;
                        final isAnswered = answeredQuestions[index];
                        final borderColor = isCurrent
                            ? _blue
                            : isAnswered
                                ? _green
                                : _unansweredBorder;
                        return OutlinedButton(
                          key: ValueKey(
                            'exam-navigation-question-${index + 1}',
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            foregroundColor: const Color(0xFF0F172A),
                            backgroundColor: isAnswered && !isCurrent
                                ? _greenFill
                                : Colors.white,
                            side: BorderSide(
                              color: borderColor,
                              width: isCurrent ? 2 : 1,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: () {
                            onQuestionSelected(index);
                            Navigator.pop(context);
                          },
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              color: isAnswered && !isCurrent
                                  ? const Color(0xFF047857)
                                  : const Color(0xFF0F172A),
                              fontWeight: isCurrent || isAnswered
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 14,
                        runSpacing: 8,
                        children: [
                          _LegendItem(
                            color: _green,
                            label: context.tr('Answered'),
                          ),
                          _LegendItem(
                            color: _unansweredBorder,
                            label: context.tr('Unanswered'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const ValueKey('exam-navigation-close-button'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF0F172A),
                        foregroundColor: Colors.white,
                        shape: const StadiumBorder(),
                      ),
                      onPressed: () => Navigator.pop(context),
                      child: Text(context.tr('Close')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(label, style: Theme.of(context).textTheme.bodySmall),
        ],
      );
}

class ExamNavigationButton extends StatelessWidget {
  const ExamNavigationButton({
    super.key,
    required this.onPressed,
  });

  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: context.tr('Exam Navigation'),
        child: SizedBox(
          width: 55,
          height: 55,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                color: const Color(0xFF1D63ED).withValues(alpha: .24),
                width: 1.5,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF1D63ED).withValues(alpha: .14),
                  blurRadius: 12,
                  spreadRadius: 1,
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.all(1.5),
              child: Material(
                color: const Color(0xFF1D63ED),
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  key: const ValueKey('exam-navigation-button'),
                  onTap: onPressed,
                  borderRadius: BorderRadius.circular(14),
                  child: const Center(
                    child: Icon(
                      Icons.grid_view_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}
