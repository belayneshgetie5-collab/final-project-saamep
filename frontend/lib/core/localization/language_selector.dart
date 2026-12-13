import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'app_localizations.dart';
import 'language_controller.dart';

class GlobalLanguageBar extends StatelessWidget {
  const GlobalLanguageBar({super.key});

  @override
  Widget build(BuildContext context) => _LanguageControl(
        key: const ValueKey('language-control'),
      );
}

class _LanguageControl extends StatefulWidget {
  const _LanguageControl({super.key});

  @override
  State<_LanguageControl> createState() => _LanguageControlState();
}

class _LanguageControlState extends State<_LanguageControl> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LanguageController>();
    return Material(
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Semantics(
                    button: true,
                    label: context.tr('Language'),
                    child: InkWell(
                      key: const ValueKey('language-dropdown'),
                      borderRadius: BorderRadius.circular(10),
                      onTap: () => setState(() => _expanded = !_expanded),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.language, size: 19),
                            const SizedBox(width: 6),
                            Text(
                              controller.languageCode == 'am'
                                  ? 'አማርኛ'
                                  : 'English',
                            ),
                            const Icon(Icons.arrow_drop_down),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 150),
              child: _expanded
                  ? Align(
                      alignment: Alignment.centerRight,
                      child: Padding(
                        padding: const EdgeInsets.only(right: 12, bottom: 8),
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _LanguageOption(
                                code: 'en',
                                label: 'English',
                                selected: controller.languageCode == 'en',
                                onSelected: () => _select(context, 'en'),
                              ),
                              _LanguageOption(
                                code: 'am',
                                label: 'አማርኛ',
                                selected: controller.languageCode == 'am',
                                onSelected: () => _select(context, 'am'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _select(BuildContext context, String code) async {
    setState(() => _expanded = false);
    try {
      await context.read<LanguageController>().setLanguage(code);
    } catch (error) {
      if (!context.mounted) return;
      final messenger = ScaffoldMessenger.maybeOf(context);
      if (messenger == null) {
        debugPrint('Language preference could not be synced: $error');
      } else {
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              '${context.tr('Language preference could not be synced')}: $error',
            ),
          ),
        );
      }
    }
  }
}

class _LanguageOption extends StatelessWidget {
  const _LanguageOption({
    required this.code,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String code;
  final String label;
  final bool selected;
  final VoidCallback onSelected;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: InkWell(
          key: ValueKey('language-option-$code'),
          onTap: onSelected,
          child: SizedBox(
            width: 150,
            height: 44,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  Expanded(child: Text(label)),
                  if (selected) const Icon(Icons.check, size: 18),
                ],
              ),
            ),
          ),
        ),
      );
}
