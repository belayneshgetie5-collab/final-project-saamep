import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/app_localizations.dart';
import '../localization/language_controller.dart';
import '../theme/appearance_provider.dart';

const _chromeLime = Color(0xFF65A30D);
const _chromeEmerald = Color(0xFF059669);
const _chromeDarkGray = Color(0xFF5A5B5E);
const _chromeMint = Color(0xFFECFDF5);
const _chromeBorder = Color(0xFFE2E8F0);

class DashboardChromeHeader extends StatelessWidget
    implements PreferredSizeWidget {
  const DashboardChromeHeader({
    super.key,
    required this.title,
    required this.sections,
    required this.selectedIndex,
    required this.onSectionSelected,
    required this.onSignOut,
    this.menuTooltip,
    this.showMenuButton = false,
    this.actions = const [],
  });

  static const double _height = 104;

  final String title;
  final List<String> sections;
  final int selectedIndex;
  final ValueChanged<int> onSectionSelected;
  final VoidCallback onSignOut;
  final String? menuTooltip;
  final bool showMenuButton;
  final List<Widget> actions;

  @override
  Size get preferredSize => const Size.fromHeight(_height);

  @override
  Widget build(BuildContext context) => Material(
        color: _chromeEmerald,
        child: SafeArea(
          bottom: false,
          child: SizedBox(
            height: _height,
            child: Column(
              children: [
                const _DashboardUtilityBar(),
                Expanded(
                  child: _DashboardNavigationBar(
                    title: title,
                    sections: sections,
                    selectedIndex: selectedIndex,
                    onSectionSelected: onSectionSelected,
                    onSignOut: onSignOut,
                    menuTooltip: menuTooltip,
                    showMenuButton: showMenuButton,
                    actions: actions,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _DashboardUtilityBar extends StatelessWidget {
  const _DashboardUtilityBar();

  @override
  Widget build(BuildContext context) {
    final language = Provider.of<LanguageController?>(context);
    final appearance = Provider.of<AppearanceProvider?>(context);
    return Container(
      height: 40,
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFF65A30D),
            Color(0xFF059669),
            Color(0xFF0F766E),
          ],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1440),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 600;
                return Row(
                  children: [
                    Expanded(
                      child: Text(
                        compact
                            ? context.tr('SAAMEP PORTAL')
                            : context.tr('MAU COMMUNITY SCHOOL'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          letterSpacing: .6,
                        ),
                      ),
                    ),
                    if (!compact) ...[
                      _UtilityLink(
                        label: context.tr('GET ANDROID APP'),
                        route: '/apps',
                      ),
                      _UtilityLink(
                        label: context.tr('SUPPORT'),
                        route: '/contact',
                      ),
                    ],
                    TextButton(
                      onPressed: language == null
                          ? null
                          : () => _changeLanguage(context, language),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 7),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        textStyle: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      child: Text(
                        language?.languageCode == 'am' ? 'አማርኛ' : 'ENG / አማርኛ',
                      ),
                    ),
                    IconButton(
                      tooltip: context.tr('Toggle light or dark theme'),
                      onPressed: appearance == null
                          ? null
                          : () => _toggleTheme(context, appearance),
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints:
                          const BoxConstraints.tightFor(width: 34, height: 34),
                      color: Colors.white,
                      icon: Icon(
                        appearance?.darkMode == true
                            ? Icons.light_mode_rounded
                            : Icons.dark_mode_rounded,
                        size: 18,
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _changeLanguage(
    BuildContext context,
    LanguageController language,
  ) async {
    try {
      await language.setLanguage(language.languageCode == 'am' ? 'en' : 'am');
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content:
                Text('${context.tr('Could not change language')}: $error')),
      );
    }
  }

  Future<void> _toggleTheme(
    BuildContext context,
    AppearanceProvider appearance,
  ) async {
    try {
      await appearance.setDarkMode(!appearance.darkMode);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(
                '${context.tr('Could not save theme preference')}: $error')),
      );
    }
  }
}

class _UtilityLink extends StatelessWidget {
  const _UtilityLink({required this.label, required this.route});

  final String label;
  final String route;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => Navigator.of(context).pushNamed(route),
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: const Size(0, 32),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
          ),
        ),
        child: Text(label),
      );
}

class _DashboardNavigationBar extends StatelessWidget {
  const _DashboardNavigationBar({
    required this.title,
    required this.sections,
    required this.selectedIndex,
    required this.onSectionSelected,
    required this.onSignOut,
    required this.showMenuButton,
    required this.actions,
    this.menuTooltip,
  });

  final String title;
  final List<String> sections;
  final int selectedIndex;
  final ValueChanged<int> onSectionSelected;
  final VoidCallback onSignOut;
  final bool showMenuButton;
  final List<Widget> actions;
  final String? menuTooltip;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: const Border(
            bottom: BorderSide(color: _chromeBorder),
          ),
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 860;
                  return Row(
                    children: [
                      _DashboardBrand(title: title, compact: !wide),
                      if (wide)
                        Expanded(
                          child: _DesktopSectionSelector(
                            sections: sections,
                            selectedIndex: selectedIndex,
                            onSelected: onSectionSelected,
                          ),
                        )
                      else
                        const Spacer(),
                      if (actions.isNotEmpty)
                        wide
                            ? Row(
                                mainAxisSize: MainAxisSize.min,
                                children: actions,
                              )
                            : Flexible(
                                child: SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: actions,
                                  ),
                                ),
                              ),
                      if (!wide && (sections.isNotEmpty || showMenuButton))
                        _CompactSectionSelector(
                          sections: sections,
                          selectedIndex: selectedIndex,
                          onSelected: onSectionSelected,
                          tooltip: menuTooltip,
                        ),
                      if (wide)
                        TextButton.icon(
                          onPressed: onSignOut,
                          icon: const Icon(Icons.logout_rounded, size: 18),
                          label: Text(context.tr('Sign Out')),
                          style: TextButton.styleFrom(
                            foregroundColor:
                                Theme.of(context).colorScheme.onSurface,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                          ),
                        )
                      else
                        IconButton(
                          tooltip: context.tr('Sign Out'),
                          onPressed: onSignOut,
                          icon: const Icon(Icons.logout_rounded),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
}

class _DashboardBrand extends StatelessWidget {
  const _DashboardBrand({
    required this.title,
    required this.compact,
  });

  final String title;
  final bool compact;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: _chromeEmerald,
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: const Text(
              'MA',
              style: TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          if (!compact) ...[
            const SizedBox(width: 9),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 190),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ],
        ],
      );
}

class _DesktopSectionSelector extends StatelessWidget {
  const _DesktopSectionSelector({
    required this.sections,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<String> sections;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var index = 0; index < sections.length; index++)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _DashboardSectionButton(
                  label: context.tr(sections[index]),
                  selected: selectedIndex == index,
                  onPressed: () => onSelected(index),
                ),
              ),
          ],
        ),
      );
}

class _DashboardSectionButton extends StatelessWidget {
  const _DashboardSectionButton({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor:
              selected ? const Color(0xFF047857) : const Color(0xFF334155),
          backgroundColor: selected ? _chromeMint : Colors.transparent,
          side: BorderSide(
            color: selected ? const Color(0xFF064E3B) : Colors.transparent,
            width: selected ? 1.5 : 0,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          minimumSize: const Size(0, 38),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
          textStyle: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      );
}

class _CompactSectionSelector extends StatelessWidget {
  const _CompactSectionSelector({
    required this.sections,
    required this.selectedIndex,
    required this.onSelected,
    this.tooltip,
  });

  final List<String> sections;
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final String? tooltip;

  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
        tooltip: tooltip ?? context.tr('Open navigation'),
        initialValue: selectedIndex >= 0 && selectedIndex < sections.length
            ? selectedIndex
            : null,
        onSelected: onSelected,
        itemBuilder: (context) => [
          for (var index = 0; index < sections.length; index++)
            PopupMenuItem<int>(
              value: index,
              child: Row(
                children: [
                  if (index == selectedIndex)
                    const Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: _chromeEmerald,
                    )
                  else
                    const SizedBox(width: 18),
                  const SizedBox(width: 8),
                  Text(context.tr(sections[index])),
                ],
              ),
            ),
        ],
        child: const Padding(
          padding: EdgeInsets.all(10),
          child: Icon(Icons.menu_rounded),
        ),
      );
}

class DashboardChromeBody extends StatelessWidget {
  const DashboardChromeBody({
    super.key,
    required this.child,
  });

  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainerLowest,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: child,
          ),
        ),
      );
}

class DashboardChromeFooter extends StatelessWidget {
  const DashboardChromeFooter({
    super.key,
    this.child,
  });

  final Widget? child;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: _chromeDarkGray,
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (child != null)
                NavigationBarTheme(
                  data: NavigationBarThemeData(
                    backgroundColor: _chromeDarkGray,
                    indicatorColor: _chromeLime,
                    iconTheme: WidgetStateProperty.resolveWith(
                      (states) => IconThemeData(
                        color: states.contains(WidgetState.selected)
                            ? Colors.white
                            : const Color(0xFFE2E8F0),
                      ),
                    ),
                    labelTextStyle: WidgetStateProperty.resolveWith(
                      (states) => TextStyle(
                        color: states.contains(WidgetState.selected)
                            ? Colors.white
                            : const Color(0xFFE2E8F0),
                        fontSize: 11,
                        fontWeight: states.contains(WidgetState.selected)
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                  child: child!,
                ),
              const _InstitutionalFooterLine(),
            ],
          ),
        ),
      );
}

class _InstitutionalFooterLine extends StatelessWidget {
  const _InstitutionalFooterLine();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: _chromeDarkGray,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1440),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 700;
                final badge = Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: _chromeEmerald,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'MA',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                );
                final title = Text(
                  context.tr('Mekdela Amba University Community School'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFA3E635),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                );
                final details = Text(
                  '${context.tr('6 Core Ministry Subjects')}   ·   +251 33 220 0110',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w500,
                  ),
                );

                if (compact) {
                  return Row(
                    children: [
                      badge,
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [title, details],
                        ),
                      ),
                    ],
                  );
                }
                return Row(
                  children: [
                    badge,
                    const SizedBox(width: 10),
                    Expanded(child: title),
                    const SizedBox(width: 16),
                    details,
                  ],
                );
              },
            ),
          ),
        ),
      );
}
