import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/localization/app_localizations.dart';
import '../../core/localization/language_controller.dart';
import '../../core/theme/appearance_provider.dart';
import '../auth/domain/entities/auth_user_entity.dart';
import '../auth/presentation/providers/auth_provider.dart';

const _portalGreen = Color(0xFF168A48);
const _portalLime = Color(0xFF65A30D);
const _footerLime = Color(0xFFA3E635);
const _portalPhone = '+251 33 220 0110';
const _portalEmail = 'saamep-support@mekdela.edu.et';

const _portalSubjects = [
  _PortalSubject(
    name: 'Social Studies',
    amharicName: 'ሕብረተሰብ',
    code: 'SOC-G8',
    teacher: 'Abebe Demisse',
    items: 15,
  ),
  _PortalSubject(
    name: 'Amharic',
    amharicName: 'አማርኛ',
    code: 'AMH-G8',
    teacher: 'Belaynesh Getie',
    items: 15,
  ),
  _PortalSubject(
    name: 'English',
    amharicName: 'እንግሊዝኛ',
    code: 'ENG-G8',
    teacher: 'Bethlehem Tadesse',
    items: 27,
  ),
  _PortalSubject(
    name: 'Mathematics',
    amharicName: 'ሒሳብ',
    code: 'MATH-G8',
    teacher: 'Dawit Solomon',
    items: 31,
  ),
  _PortalSubject(
    name: 'General Science',
    amharicName: 'አጠቃላይ ሳይንስ',
    code: 'SCI-G8',
    teacher: 'Tigist Worku',
    items: 29,
  ),
  _PortalSubject(
    name: 'Citizenship',
    amharicName: 'ዜግነት',
    code: 'CIV-G8',
    teacher: 'Yohannes Girma',
    items: 15,
  ),
];

class _PortalSubject {
  const _PortalSubject({
    required this.name,
    required this.amharicName,
    required this.code,
    required this.teacher,
    required this.items,
  });

  final String name;
  final String amharicName;
  final String code;
  final String teacher;
  final int items;
}

String _p(BuildContext context, String en, String am) =>
    AppLocalizations.of(context).isAmharic ? am : en;

Color _mutedTextColor(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFFCBD5E1)
        : const Color(0xFF475569);

void _go(BuildContext context, String route) =>
    Navigator.of(context).pushNamed(route);

class PublicPortalOverviewScreen extends StatefulWidget {
  const PublicPortalOverviewScreen({
    super.key,
    this.initialPage,
  });

  final String? initialPage;

  @override
  State<PublicPortalOverviewScreen> createState() =>
      _PublicPortalOverviewScreenState();
}

class _PublicPortalOverviewScreenState
    extends State<PublicPortalOverviewScreen> {
  final _searchController = TextEditingController();
  String _search = '';
  String? _openMenu;
  Timer? _menuCloseTimer;
  String _publicPage = 'apps';
  bool _initialPageResolved = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialPageResolved) return;

    final route = ModalRoute.of(context);
    _publicPage = widget.initialPage ??
        (route?.settings.name == '/portal/overview' ? 'apps' : 'overview');
    if (route?.settings.arguments == 'overview') {
      _publicPage = 'overview';
    }
    _initialPageResolved = true;
  }

  void _openMenuForHover(String menu) {
    _cancelMenuClose();
    if (_openMenu != menu) {
      setState(() => _openMenu = menu);
    }
  }

  void _toggleMenu(String menu) {
    _cancelMenuClose();
    setState(() => _openMenu = _openMenu == menu ? null : menu);
  }

  void _scheduleMenuClose(String menu) {
    _cancelMenuClose();
    _menuCloseTimer = Timer(const Duration(milliseconds: 140), () {
      if (mounted && _openMenu == menu) {
        setState(() => _openMenu = null);
      }
    });
  }

  void _cancelMenuClose() {
    _menuCloseTimer?.cancel();
    _menuCloseTimer = null;
  }

  void _closeMenu() {
    _cancelMenuClose();
    if (_openMenu != null) {
      setState(() => _openMenu = null);
    }
  }

  @override
  void dispose() {
    _menuCloseTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_publicPage == 'apps') {
      return const PublicPortalAppsScreen();
    }

    final visibleSubjects = _portalSubjects.where((subject) {
      final query = _search.trim().toLowerCase();
      return query.isEmpty ||
          subject.name.toLowerCase().contains(query) ||
          subject.amharicName.toLowerCase().contains(query) ||
          subject.code.toLowerCase().contains(query) ||
          subject.teacher.toLowerCase().contains(query);
    }).toList();

    return Scaffold(
      body: Column(
        children: [
          _UtilityBar(
            searchController: _searchController,
            onSearchChanged: (value) => setState(() => _search = value),
          ),
          Expanded(
            child: Stack(
              children: [
                Column(
                  children: [
                    _PortalNavbar(
                      openMenu: _openMenu,
                      onMenuHover: _openMenuForHover,
                      onMenuTap: _toggleMenu,
                      onMenuExit: _scheduleMenuClose,
                    ),
                    Expanded(
                      child: CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(child: _hero(context)),
                          SliverToBoxAdapter(
                            child: _subjectSection(context, visibleSubjects),
                          ),
                          SliverToBoxAdapter(child: _aboutSection(context)),
                          SliverToBoxAdapter(child: _portalsSection(context)),
                          const SliverToBoxAdapter(
                            child: PublicPortalFooter(),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_openMenu != null)
                  Positioned.fill(
                    top: 64,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _closeMenu,
                      child: const SizedBox.expand(),
                    ),
                  ),
                Positioned(
                  top: 64,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    ignoring: _openMenu == null,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final width = constraints.maxWidth >= 912
                            ? 880.0
                            : constraints.maxWidth - 32;
                        return Center(
                          child: SizedBox(
                            width: width,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 180),
                              switchInCurve: Curves.easeOutCubic,
                              switchOutCurve: Curves.easeInCubic,
                              transitionBuilder: (child, animation) =>
                                  FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween<Offset>(
                                    begin: const Offset(0, -0.035),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                              child: _openMenu == null
                                  ? const SizedBox.shrink(
                                      key: ValueKey('portal-menu-closed'),
                                    )
                                  : _MegaMenu(
                                      key: ValueKey(_openMenu),
                                      title: _openMenu!,
                                      onClose: _closeMenu,
                                      onMouseEnter: _cancelMenuClose,
                                      onMouseExit: _scheduleMenuClose,
                                    ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _hero(BuildContext context) => Container(
        width: double.infinity,
        color: Theme.of(context).colorScheme.surface,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final narrow = constraints.maxWidth < 900;
                final text = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _Eyebrow(
                      _p(
                        context,
                        'Mekdela Amba University Community School · Center 04-2016-MA',
                        'መቅደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ት/ቤት · ማዕከል 04-2016-MA',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _p(
                        context,
                        'Grade 8 Ministry Exam Preparation Built for Ethiopian Schools',
                        'ለኢትዮጵያ ትምህርት ቤቶች የተዘጋጀ የ8ኛ ክፍል የሚኒስቴር ፈተና ዝግጅት',
                      ),
                      style: const TextStyle(
                        fontSize: 32,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _p(
                        context,
                        'SAAMEP connects Students, Teachers, Parents, and School Administrators around one shared Grade 8 curriculum with offline PDFs, 2015–2019 E.C. exams, and Groq AI explanations.',
                        'ሳአምኢፕ ተማሪዎችን፣ መምህራንን፣ ወላጆችንና የትምህርት ቤት አስተዳዳሪዎችን በአንድ የ8ኛ ክፍል ሥርዓተ ትምህርት፣ ከመስመር ውጭ በሚነበቡ PDF ፋይሎች፣ በ2015–2019 ዓ.ም. ፈተናዎችና በGroq AI ማብራሪያዎች ያገናኛል።',
                      ),
                      style: TextStyle(
                        fontSize: 14,
                        color: _mutedTextColor(context),
                        height: 1.6,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => _go(context, '/login'),
                          icon: const Icon(Icons.login_rounded, size: 18),
                          label: Text(
                            '${_p(context, 'Open Portal & Sign In', 'ወደ ፖርታሉ ይግቡ')} →',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF059669),
                            foregroundColor: Colors.white,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _go(context, '/apps'),
                          icon: const Icon(Icons.android_rounded, size: 18),
                          label: Text(
                            _p(context, 'Download Android APK',
                                'የAndroid APK ያውርዱ'),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor:
                                Theme.of(context).colorScheme.onSurface,
                            backgroundColor:
                                Theme.of(context).colorScheme.surface,
                            minimumSize: const Size(0, 38),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 10,
                            ),
                            side: BorderSide(
                              color:
                                  Theme.of(context).colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
                const artwork = _HeroArtwork();
                return Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: narrow
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [text, const SizedBox(height: 24), artwork],
                        )
                      : Row(
                          children: [
                            Expanded(flex: 7, child: text),
                            const SizedBox(width: 32),
                            const Expanded(flex: 5, child: _HeroArtwork()),
                          ],
                        ),
                );
              },
            ),
          ),
        ),
      );

  Widget _subjectSection(
    BuildContext context,
    List<_PortalSubject> subjects,
  ) =>
      _SectionFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final title = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '01.',
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        Text(
                          _p(
                            context,
                            'Six Grade 8 Curriculum Subjects',
                            'ስድስቱ የ8ኛ ክፍል ትምህርቶች',
                          ),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _p(
                        context,
                        'Explore the complete MAU Community School Grade 8 curriculum.',
                        'የመቅደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ት/ቤት ሙሉ የ8ኛ ክፍል ሥርዓተ ትምህርትን ይመልከቱ።',
                      ),
                      style: TextStyle(
                        color: _mutedTextColor(context),
                        fontSize: 13,
                      ),
                    ),
                  ],
                );
                final link = TextButton.icon(
                  onPressed: () => _go(context, '/login'),
                  icon: const Icon(Icons.open_in_new_rounded, size: 16),
                  label: Text(
                    _p(
                      context,
                      'Explore in Student Dashboard',
                      'በተማሪ ዳሽቦርድ ውስጥ ይመልከቱ',
                    ),
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFF059669),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    minimumSize: const Size(0, 36),
                  ),
                );
                return constraints.maxWidth < 700
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [title, const SizedBox(height: 8), link],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: title),
                          link,
                        ],
                      );
              },
            ),
            const SizedBox(height: 22),
            if (subjects.isEmpty)
              _EmptySearchResult(
                text: _p(
                  context,
                  'No matching subjects. Try another search.',
                  'የሚዛመድ ትምህርት አልተገኘም። ሌላ ፍለጋ ይሞክሩ።',
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900
                      ? 3
                      : constraints.maxWidth >= 600
                          ? 2
                          : 1;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: subjects.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      childAspectRatio: 1.8,
                    ),
                    itemBuilder: (context, index) => _SubjectCard(
                      subject: subjects[index],
                      onTap: () => _go(context, '/login'),
                    ),
                  );
                },
              ),
          ],
        ),
      );

  Widget _aboutSection(BuildContext context) => _SectionFrame(
        background: Theme.of(context).colorScheme.surfaceContainerLow,
        child: Column(
          children: [
            const SizedBox(height: 36),
            Text(
              _p(context, 'About Us', 'ስለ እኛ'),
              style: const TextStyle(
                color: _portalLime,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 18),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: _portalLime,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                _p(
                  context,
                  "As We Drive Ethiopia's Digital Education Transformation And Empower Grade 8 Students With Smart Exam Solutions.",
                  'የኢትዮጵያን የዲጂታል ትምህርት ሽግግር በማሳደግ የ8ኛ ክፍል ተማሪዎችን በዘመናዊ የፈተና መፍትሄዎች እናበረታታለን።',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                    ),
              ),
            ),
            const SizedBox(height: 36),
            LayoutBuilder(
              builder: (context, constraints) {
                final cardWidth = constraints.maxWidth < 720
                    ? constraints.maxWidth
                    : (constraints.maxWidth - 20) / 2;
                return Wrap(
                  spacing: 20,
                  runSpacing: 34,
                  children: [
                    _AboutCard(
                      width: cardWidth,
                      icon: Icons.history_edu_rounded,
                      title: _p(
                        context,
                        'Brief Historical Review & Problem Statement',
                        'አጭር ታሪካዊ ግምገማና የችግሩ መግለጫ',
                      ),
                      body: _p(
                        context,
                        'Past exam preparation has often relied on paper collections, manual organization, and delayed feedback. SAAMEP brings those resources into one accessible learning experience and helps learners review their progress sooner.',
                        'የቀድሞ ፈተና ዝግጅት በወረቀት ስብስቦች፣ በእጅ አደረጃጀትና በዘገየ ግብረመልስ ላይ ይመሰረት ነበር። ሳአምኢፕ እነዚህን ሀብቶች በአንድ ተደራሽ የትምህርት መድረክ ያቀናጃል።',
                      ),
                    ),
                    _AboutCard(
                      width: cardWidth,
                      icon: Icons.flag_rounded,
                      title: _p(
                        context,
                        'Establishment & Mission of SAAMEP',
                        'የሳአምኢፕ መመስረትና ተልዕኮ',
                      ),
                      body: _p(
                        context,
                        'SAAMEP brings together six Grade 8 subject textbooks, Ministry exam papers from 2015–2019 E.C., offline SQLite reading, adaptive 3- and 7-day study plans, and Groq AI explanations to support focused preparation.',
                        'ሳአምኢፕ ስድስቱን የ8ኛ ክፍል መጽሐፍት፣ ከ2015–2019 ዓ.ም. የሚኒስቴር ፈተናዎችን፣ ከመስመር ውጭ የSQLite ንባብን፣ 3 እና 7 ቀን የጥናት እቅዶችን እና የGroq AI ማብራሪያዎችን ያቀናጃል።',
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      );

  Widget _portalsSection(BuildContext context) => _SectionFrame(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _SectionHeading(
              eyebrow: '02',
              title: _p(
                context,
                'Four Connected System Portals',
                'አራቱ የተቀናጁ የስርዓት ፖርታሎች',
              ),
            ),
            const SizedBox(height: 22),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 900
                    ? 4
                    : constraints.maxWidth >= 540
                        ? 2
                        : 1;
                final portals = [
                  _PortalCardData(
                    icon: Icons.school_rounded,
                    title: _p(context, 'Student Portal', 'የተማሪ ፖርታል'),
                    description: _p(
                      context,
                      'Books, 2015–2019 E.C. Exams, Groq Explain This, 3/7-Day Study Plan.',
                      'መጽሐፍት፣ የ2015–2019 ዓ.ም. ፈተናዎች፣ የGroq ማብራሪያና የ3/7 ቀን የጥናት እቅድ።',
                    ),
                  ),
                  _PortalCardData(
                    icon: Icons.menu_book_rounded,
                    title: _p(context, 'Teacher Dashboard', 'የመምህር ዳሽቦርድ'),
                    description: _p(
                      context,
                      'Organize learning materials and review class preparation activity.',
                      'የትምህርት ማቴሪያሎችን ያደራጁና የክፍል ዝግጅት እንቅስቃሴን ይከታተሉ።',
                    ),
                  ),
                  _PortalCardData(
                    icon: Icons.family_restroom_rounded,
                    title: _p(context, 'Parent View-Only', 'የወላጅ እይታ'),
                    description: _p(
                      context,
                      'View a linked learner’s progress and published official results.',
                      'የተገናኘ ተማሪን እድገትና የታተሙ ኦፊሴላዊ ውጤቶችን ይመልከቱ።',
                    ),
                  ),
                  _PortalCardData(
                    icon: Icons.admin_panel_settings_rounded,
                    title: _p(context, 'Admin Console', 'የአስተዳዳሪ መቆጣጠሪያ'),
                    description: _p(
                      context,
                      'Manage school access, exam submissions, and official result publishing.',
                      'የትምህርት ቤት መዳረሻን፣ የፈተና ማስገባቶችንና የውጤት ህትመትን ያስተዳድሩ።',
                    ),
                  ),
                ];
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: portals.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    mainAxisExtent: columns == 4
                        ? 160
                        : columns == 2
                            ? 172
                            : 150,
                  ),
                  itemBuilder: (context, index) {
                    final portal = portals[index];
                    return _PortalCard(
                      icon: portal.icon,
                      title: portal.title,
                      description: portal.description,
                    );
                  },
                );
              },
            ),
          ],
        ),
      );
}

class PublicPortalAboutScreen extends StatelessWidget {
  const PublicPortalAboutScreen({super.key});

  @override
  Widget build(BuildContext context) => _MinimalPortalPage(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _p(context, 'About SAAMEP', 'ስለ ሳአምኢፕ'),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                        color: const Color(0xFF2563EB),
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 14),
                Text(
                  _p(
                    context,
                    'Smart Grade 8 Ministry Exam Preparation Platform — MAU Community School',
                    'ዘመናዊ የ8ኛ ክፍል የሚኒስቴር ፈተና ዝግጅት መድረክ — መቅደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ት/ቤት',
                  ),
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 28),
                OutlinedButton(
                  onPressed: () => _go(context, '/overview'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF2563EB),
                    side: const BorderSide(color: Color(0xFF2563EB)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 17,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    _p(
                      context,
                      'Learn More About SAAMEP & MAU Community School.',
                      'ስለ ሳአምኢፕ እና መቅደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ት/ቤት ተጨማሪ ይወቁ።',
                    ),
                    style: const TextStyle(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class PublicPortalAppsScreen extends StatelessWidget {
  const PublicPortalAppsScreen({super.key});

  @override
  Widget build(BuildContext context) => _FullPortalPage(
        child: _SectionFrame(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _p(
                  context,
                  'SAAMEP Mobile & Web Apps',
                  'የሳአምኢፕ ሞባይል እና ድር መተግበሪያዎች',
                ),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: const Color(0xFF0284C7),
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 24),
              _appSpotlight(context),
              const SizedBox(height: 26),
              _appFeatures(context),
              const SizedBox(height: 28),
              Text(
                _p(context, 'Online Services & Resources',
                    'የድር አገልግሎቶችና መርጃዎች'),
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 14),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 900
                      ? 3
                      : constraints.maxWidth >= 580
                          ? 2
                          : 1;
                  final apps = _appListings(context);
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: apps.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                      mainAxisExtent: 204,
                    ),
                    itemBuilder: (context, index) => _AppListingCard(
                      app: apps[index],
                      onDetails: () => _showAppDetails(context, apps[index]),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      );

  Widget _appSpotlight(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE2E8F0)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x100F172A),
              blurRadius: 22,
              offset: Offset(0, 9),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final image = ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 245,
                width: double.infinity,
                child: Image.asset(
                  'assets/images/mau_hero.png',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const _EmeraldArtworkFallback(),
                ),
              ),
            );
            final details = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _p(context, 'SAAMEP Grade 8 Mobile', 'ሳአምኢፕ የ8ኛ ክፍል ሞባይል'),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                      ),
                ),
                const SizedBox(height: 10),
                Text(
                  _p(
                    context,
                    'A connected school portal for Grade 8 learning, exam preparation, and role-based access.',
                    'ለ8ኛ ክፍል ትምህርት፣ የፈተና ዝግጅትና በሚና የተመሰረተ መዳረሻ የተቀናጀ የትምህርት ቤት ፖርታል።',
                  ),
                  style: TextStyle(
                    color: _mutedTextColor(context),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 15),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    _AppMetadataPill(
                      icon: Icons.android_rounded,
                      label: _p(context, 'Android 7.0+', 'Android 7.0+'),
                    ),
                    _AppMetadataPill(
                      icon: Icons.school_outlined,
                      label: _p(context, 'Free School Access', 'ነፃ የት/ቤት መዳረሻ'),
                    ),
                    _AppMetadataPill(
                      icon: Icons.offline_pin_outlined,
                      label: _p(
                          context, 'Offline SQFlite Ready', 'ከመስመር ውጭ SQFlite'),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    FilledButton.icon(
                      onPressed: () => _showApkInstructions(context),
                      icon: const Icon(Icons.download_rounded),
                      label: Text(
                        _p(context, 'Download Android APK',
                            'የAndroid APK ያውርዱ'),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: _portalLime,
                        foregroundColor: Colors.white,
                      ),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => _go(context, '/login'),
                      icon: const Icon(Icons.open_in_new_rounded),
                      label: Text(
                        _p(context, 'Open Web Portal', 'የድር ፖርታሉን ይክፈቱ'),
                      ),
                    ),
                  ],
                ),
              ],
            );
            return constraints.maxWidth < 760
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [image, const SizedBox(height: 20), details],
                  )
                : Row(
                    children: [
                      Expanded(flex: 5, child: image),
                      const SizedBox(width: 26),
                      Expanded(flex: 7, child: details),
                    ],
                  );
          },
        ),
      );

  Widget _appFeatures(BuildContext context) {
    final features = [
      (
        '01. Six Core Grade 8 Subjects',
        '01. ስድስት ዋና ዋና የ8ኛ ክፍል ትምህርቶች',
        Icons.menu_book_rounded,
        'Mathematics, English, General Science, Social Studies, Citizenship, and Amharic.',
        'ሒሳብ፣ እንግሊዝኛ፣ አጠቃላይ ሳይንስ፣ ሕብረተሰብ፣ ዜግነትና አማርኛ።',
      ),
      (
        '02. Mock & Regional Exams',
        '02. የልምምድና ክልላዊ ፈተናዎች',
        Icons.fact_check_outlined,
        'Practice with Grade 8 Ministry exam materials from 2015–2019 E.C.',
        'ከ2015–2019 ዓ.ም. የ8ኛ ክፍል የሚኒስቴር ፈተናዎች ጋር ይለማመዱ።',
      ),
      (
        '03. Groq AI & Study Plans',
        '03. Groq AI እና የጥናት እቅዶች',
        Icons.lightbulb_outline_rounded,
        'Review explanations and adaptive 3- and 7-day study plans.',
        'ማብራሪያዎችንና ተለዋዋጭ የ3 እና 7 ቀን የጥናት እቅዶችን ይጠቀሙ።',
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 900
            ? 3
            : constraints.maxWidth >= 580
                ? 2
                : 1;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: features.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: columns,
            crossAxisSpacing: 14,
            mainAxisSpacing: 14,
            mainAxisExtent: 158,
          ),
          itemBuilder: (context, index) {
            final feature = features[index];
            return _AppFeatureCard(
              title: _p(context, feature.$1, feature.$2),
              icon: feature.$3,
              description: _p(context, feature.$4, feature.$5),
            );
          },
        );
      },
    );
  }

  List<_PortalAppListing> _appListings(BuildContext context) => [
        _PortalAppListing(
          title: _p(context, 'SAAMEP Grade 8 App', 'ሳአምኢፕ የ8ኛ ክፍል መተግበሪያ'),
          description: _p(
            context,
            'Grade 8 learning and exam preparation in one school app.',
            'የ8ኛ ክፍል ትምህርትና የፈተና ዝግጅት በአንድ የትምህርት ቤት መተግበሪያ።',
          ),
          metadata: _p(
            context,
            'Android APK · Size varies by release',
            'Android APK · መጠኑ እንደ ስሪቱ ይለያያል',
          ),
          icon: Icons.school_rounded,
          image: true,
          roles: const [UserRole.student],
        ),
        _PortalAppListing(
          title: _p(
              context, 'Offline PDF Textbook Pack', 'ከመስመር ውጭ የPDF መማሪያ ጥቅል'),
          description: _p(
            context,
            'Downloadable notes and textbooks for all six Grade 8 subjects.',
            'ለስድስቱም የ8ኛ ክፍል ትምህርቶች የሚወርዱ ማስታወሻዎችና መማሪያ መጻሕፍት።',
          ),
          metadata: _p(context, 'PDF pack · 6 subjects · Offline',
              'PDF · 6 ትምህርቶች · ከመስመር ውጭ'),
          icon: Icons.picture_as_pdf_rounded,
          roles: const [UserRole.student],
        ),
        _PortalAppListing(
          title: _p(
              context, 'Mock & Regional Exam Engine', 'የልምምድና ክልላዊ ፈተና ስርዓት'),
          description: _p(
            context,
            'Practice Grade 8 mock and regional examinations.',
            'የ8ኛ ክፍል የልምምድና ክልላዊ ፈተናዎችን ይለማመዱ።',
          ),
          metadata: _p(context, 'Web app · Grade 8 · Exam practice',
              'የድር መተግበሪያ · 8ኛ ክፍል · ልምምድ'),
          icon: Icons.fact_check_rounded,
          roles: const [UserRole.student],
        ),
        _PortalAppListing(
          title: _p(context, 'Groq AI "Explain This" & Plan',
              'Groq AI "ይህን አብራራ" እና እቅድ'),
          description: _p(
            context,
            'Get learning explanations and a personalized study plan.',
            'የትምህርት ማብራሪያዎችንና የግል የጥናት እቅድ ያግኙ።',
          ),
          metadata: _p(context, 'Web app · AI support · Study plans',
              'የድር መተግበሪያ · AI · የጥናት እቅድ'),
          icon: Icons.lightbulb_rounded,
          roles: const [UserRole.student],
        ),
        _PortalAppListing(
          title: _p(context, 'Parent Progress Companion', 'የወላጅ የእድገት ክትትል'),
          description: _p(
            context,
            'View linked student progress and learning activity.',
            'የተገናኘውን ተማሪ እድገትና የትምህርት እንቅስቃሴ ይመልከቱ።',
          ),
          metadata:
              _p(context, 'Web portal · Parent access', 'የድር ፖርታል · የወላጅ መዳረሻ'),
          icon: Icons.family_restroom_rounded,
          roles: const [UserRole.parent],
        ),
        _PortalAppListing(
          title:
              _p(context, 'Teacher & Admin Console', 'የመምህር እና አስተዳዳሪ መቆጣጠሪያ'),
          description: _p(
            context,
            'Role-based tools for teachers and school administrators.',
            'ለመምህራንና ለትምህርት ቤት አስተዳዳሪዎች በሚና የተመሰረቱ መሣሪያዎች።',
          ),
          metadata: _p(context, 'Web console · Teacher + admin',
              'የድር መቆጣጠሪያ · መምህር + አስተዳዳሪ'),
          icon: Icons.admin_panel_settings_rounded,
          roles: const [UserRole.teacher, UserRole.admin],
        ),
      ];

  void _showAppDetails(BuildContext context, _PortalAppListing app) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(_p(
          context,
          'App Details & Android APK',
          'የመተግበሪያ ዝርዝር እና Android APK',
        )),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                app.title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 10),
              Text(app.description),
              const SizedBox(height: 12),
              Text(
                app.metadata,
                style: TextStyle(color: _mutedTextColor(context)),
              ),
            ],
          ),
        ),
        actions: [
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 8,
            runSpacing: 8,
            children: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: Text(_p(context, 'Close', 'ዝጋ')),
              ),
              for (final role in app.roles)
                OutlinedButton(
                  onPressed: () => _openWebPortal(context, role),
                  child: Text(
                    app.roles.length == 1
                        ? _p(context, 'Open Web Portal', 'የድር ፖርታሉን ይክፈቱ')
                        : _p(
                            context,
                            '${_roleName(role)} Portal',
                            'የ${_roleNameAm(role)} ፖርታል',
                          ),
                  ),
                ),
              FilledButton.icon(
                onPressed: () => _showApkInstructions(context),
                icon: const Icon(Icons.android),
                label: Text(_p(context, 'Android APK', 'Android APK')),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _openWebPortal(BuildContext context, UserRole role) {
    Provider.of<AuthProvider?>(context, listen: false)?.setSelectedRole(role);
    final navigator = Navigator.of(context);
    navigator.pop();
    navigator.pushNamed('/login');
  }

  void _showApkInstructions(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_p(context, 'Android installation', 'የAndroid ጭነት')),
        content: Text(
          _p(
            context,
            'The school APK package is not attached to this portal yet. When provided by MAU, download it from the official school source, open the file on your Android device, and follow the installation prompt. Contact support if you need help.',
            'የትምህርት ቤቱ APK ፋይል እስካሁን ከዚህ ፖርታል ጋር አልተያያዘም። በመቅደላ አምባ ዩኒቨርሲቲ ከተሰጠ ከትክክለኛው ምንጭ ያውርዱት፣ በAndroid መሣሪያዎ ይክፈቱትና የጭነት መመሪያውን ይከተሉ። እገዛ ከፈለጉ ድጋፍን ያግኙ።',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(_p(context, 'Close', 'ዝጋ')),
          ),
        ],
      ),
    );
  }
}

class _PortalAppListing {
  const _PortalAppListing({
    required this.title,
    required this.description,
    required this.metadata,
    required this.icon,
    required this.roles,
    this.image = false,
  });

  final String title;
  final String description;
  final String metadata;
  final IconData icon;
  final List<UserRole> roles;
  final bool image;
}

class _AppMetadataPill extends StatelessWidget {
  const _AppMetadataPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: _portalGreen),
            const SizedBox(width: 5),
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
      );
}

class _AppFeatureCard extends StatelessWidget {
  const _AppFeatureCard({
    required this.title,
    required this.icon,
    required this.description,
  });

  final String title;
  final IconData icon;
  final String description;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(14),
          border:
              Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: _portalGreen, size: 25),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Text(
                description,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: _mutedTextColor(context),
                    ),
              ),
            ),
          ],
        ),
      );
}

class _AppListingCard extends StatelessWidget {
  const _AppListingCard({
    required this.app,
    required this.onDetails,
  });

  final _PortalAppListing app;
  final VoidCallback onDetails;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Expanded(
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 70,
                    height: 70,
                    child: app.image
                        ? Image.asset(
                            'assets/images/mau_hero.png',
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const _EmeraldArtworkFallback(),
                          )
                        : Container(
                            color: theme.colorScheme.surfaceContainerHighest,
                            alignment: Alignment.center,
                            child: Icon(
                              app.icon,
                              color: const Color(0xFF059669),
                              size: 32,
                            ),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        app.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        app.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _mutedTextColor(context),
                          fontSize: 11,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        app.metadata,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: _mutedTextColor(context),
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 40,
            child: FilledButton(
              onPressed: onDetails,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF65A30D),
                foregroundColor: Colors.white,
                textStyle: const TextStyle(fontWeight: FontWeight.w700),
              ),
              child: Text(_p(context, 'Details »', 'ዝርዝር »')),
            ),
          ),
        ],
      ),
    );
  }
}

String _roleName(UserRole role) => switch (role) {
      UserRole.student => 'Student',
      UserRole.teacher => 'Teacher',
      UserRole.parent => 'Parent',
      UserRole.admin => 'Admin',
    };

String _roleNameAm(UserRole role) => switch (role) {
      UserRole.student => 'ተማሪ',
      UserRole.teacher => 'መምህር',
      UserRole.parent => 'ወላጅ',
      UserRole.admin => 'አስተዳዳሪ',
    };

class PublicPortalContactScreen extends StatelessWidget {
  const PublicPortalContactScreen({super.key});

  @override
  Widget build(BuildContext context) => _MinimalPortalPage(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              _p(context, 'Contact', 'ያግኙን'),
              style: Theme.of(context).textTheme.headlineLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 12),
            Text(_p(context, 'Email', 'ኢሜይል')),
            const SizedBox(height: 6),
            SelectableText(_portalEmail),
            const SizedBox(height: 20),
            TextButton(
              onPressed: () => _go(context, '/contact-us'),
              child: Text(
                _p(
                  context,
                  'The best way to reach us is via Our Contact Page',
                  'እኛን ለማግኘት ምርጡ መንገድ የእውቂያ ገጻችን ነው',
                ),
              ),
            ),
          ],
        ),
      );
}

class PublicPortalContactUsScreen extends StatefulWidget {
  const PublicPortalContactUsScreen({super.key});

  @override
  State<PublicPortalContactUsScreen> createState() =>
      _PublicPortalContactUsScreenState();
}

class _PublicPortalContactUsScreenState
    extends State<PublicPortalContactUsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  String? _confirmation;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _FullPortalPage(
        showContactUtility: true,
        child: Column(
          children: [
            _SectionFrame(
              background: Theme.of(context).colorScheme.surfaceContainerLow,
              child: Column(
                children: [
                  Text(
                    _p(context, 'CONTACT US', 'ያግኙን'),
                    style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: _portalGreen,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.4,
                        ),
                  ),
                  const SizedBox(height: 28),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final narrow = constraints.maxWidth < 720;
                      final info = _contactInfo(context);
                      final form = _contactForm(context);
                      return narrow
                          ? Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                info,
                                const SizedBox(height: 28),
                                form
                              ],
                            )
                          : Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: info),
                                const SizedBox(width: 48),
                                Expanded(child: form),
                              ],
                            );
                    },
                  ),
                ],
              ),
            ),
            const PublicPortalFooter(),
          ],
        ),
      );

  Widget _contactInfo(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _p(context, 'Contact Info', 'የእውቂያ መረጃ'),
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
          ),
          const SizedBox(height: 18),
          _ContactLine(
            icon: Icons.location_on_outlined,
            title: _p(context, 'Address', 'አድራሻ'),
            value: _p(
              context,
              'Mekdela Amba University Community School, Ethiopia',
              'መቅደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ት/ቤት፣ ኢትዮጵያ',
            ),
          ),
          _ContactLine(
            icon: Icons.phone_outlined,
            title: _p(context, 'Phone', 'ስልክ'),
            value: _portalPhone,
          ),
          _ContactLine(
            icon: Icons.pin_drop_outlined,
            title: _p(context, 'Exam Center Code', 'የፈተና ማዕከል ኮድ'),
            value: '04-2016-MA',
          ),
          _ContactLine(
            icon: Icons.email_outlined,
            title: _p(context, 'Email', 'ኢሜይል'),
            value: _portalEmail,
          ),
        ],
      );

  Widget _contactForm(BuildContext context) => Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              decoration: InputDecoration(
                labelText: _p(context, 'Name', 'ስም'),
                border: const OutlineInputBorder(),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? _p(context, 'Enter your name', 'ስምዎን ያስገቡ')
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: _p(context, 'Email', 'ኢሜይል'),
                border: const OutlineInputBorder(),
              ),
              validator: (value) {
                final text = value?.trim() ?? '';
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text)
                    ? null
                    : _p(context, 'Enter a valid email address',
                        'ትክክለኛ ኢሜይል ያስገቡ');
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _message,
              minLines: 4,
              maxLines: 7,
              decoration: InputDecoration(
                labelText: _p(context, 'Message', 'መልዕክት'),
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
              validator: (value) => value == null || value.trim().isEmpty
                  ? _p(context, 'Enter a message', 'መልዕክት ያስገቡ')
                  : null,
            ),
            const SizedBox(height: 18),
            if (_confirmation != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  _confirmation!,
                  key: const ValueKey('portal-contact-confirmation'),
                  style: const TextStyle(
                    color: _portalGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton(
                onPressed: () {
                  if (!_formKey.currentState!.validate()) return;
                  setState(
                    () => _confirmation = _p(
                      context,
                      'Thank you. Your inquiry has been recorded.',
                      'እናመሰግናለን። ጥያቄዎ ተመዝግቧል።',
                    ),
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                ),
                child: Text(_p(context, 'SEND', 'ላክ')),
              ),
            ),
          ],
        ),
      );
}

class _FullPortalPage extends StatelessWidget {
  const _FullPortalPage({
    required this.child,
    this.showContactUtility = false,
  });
  final Widget child;
  final bool showContactUtility;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          children: [
            if (showContactUtility) const _ContactUtilityBar(),
            const _SimplePortalHeader(),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  children: [child],
                ),
              ),
            ),
          ],
        ),
      );
}

class _MinimalPortalPage extends StatelessWidget {
  const _MinimalPortalPage({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Column(
          children: [
            const _SimplePortalHeader(),
            Expanded(
              child: Stack(
                children: [
                  const Positioned.fill(child: _CornerAccents()),
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _p(context, 'All Right Reserved', 'መብቱ በሙሉ የተጠበቀ ነው'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ],
        ),
      );
}

class _UtilityBar extends StatelessWidget {
  const _UtilityBar({
    required this.searchController,
    required this.onSearchChanged,
  });

  final TextEditingController searchController;
  final ValueChanged<String> onSearchChanged;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF65A30D), Color(0xFF059669), Color(0xFF0F766E)],
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1240),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final links = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _UtilityLink(
                          label: _p(context, 'MAU COMMUNITY SCHOOL',
                              'መቅደላ አምባ ዩኒቨርሲቲ ት/ቤት'),
                          route: '/about',
                        ),
                        _UtilityLink(
                          label:
                              _p(context, 'GET ANDROID APP', 'የAndroid መተግበሪያ'),
                          route: '/apps',
                        ),
                        _UtilityLink(
                          label: _p(context, 'SUPPORT', 'ድጋፍ'),
                          route: '/contact-us',
                        ),
                      ],
                    );
                    const language = _LanguageToggle(utilityStyle: true);
                    final searchField = SizedBox(
                      width: 210,
                      height: 32,
                      child: TextField(
                        controller: searchController,
                        onChanged: onSearchChanged,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              _p(context, 'Search subjects', 'ትምህርቶችን ፈልግ'),
                          hintStyle: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                          prefixIcon: const Icon(
                            Icons.search,
                            color: Colors.white,
                            size: 17,
                          ),
                          prefixIconConstraints:
                              const BoxConstraints(minWidth: 32),
                          contentPadding: EdgeInsets.zero,
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: .14),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    );
                    const theme = _ThemeToggle(utilityStyle: true);
                    final controls = Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        language,
                        const SizedBox(width: 8),
                        searchField,
                        const SizedBox(width: 8),
                        theme,
                      ],
                    );
                    if (constraints.maxWidth >= 900) {
                      return Row(
                        children: [links, const Spacer(), controls],
                      );
                    }
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: links,
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: [language, searchField, theme],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
}

class _PortalNavbar extends StatelessWidget {
  const _PortalNavbar({
    required this.openMenu,
    required this.onMenuHover,
    required this.onMenuTap,
    required this.onMenuExit,
  });

  final String? openMenu;
  final ValueChanged<String> onMenuHover;
  final ValueChanged<String> onMenuTap;
  final ValueChanged<String> onMenuExit;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: const Border(
            bottom: BorderSide(color: Color(0xFFE2E8F0), width: 1),
          ),
        ),
        child: Column(
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1240),
                child: SizedBox(
                  height: 64,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final desktop = constraints.maxWidth >= 900;
                        final brand = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFF059669),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: const Text(
                                'MA',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              'SAAMEP · MAU',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                              ),
                            ),
                          ],
                        );
                        if (!desktop) {
                          return Row(
                            children: [
                              brand,
                              const Spacer(),
                              IconButton(
                                tooltip: _p(context, 'Open menu', 'ምናሌ ክፈት'),
                                onPressed: () => _showMobileMenu(context),
                                icon: const Icon(Icons.menu_rounded),
                              ),
                            ],
                          );
                        }
                        return Row(
                          children: [
                            brand,
                            Expanded(
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  for (final menu in const [
                                    'Subjects',
                                    'Exams & Prep',
                                    'User Portals',
                                    'About',
                                  ])
                                    MouseRegion(
                                      onEnter: (_) => onMenuHover(menu),
                                      onExit: (_) => onMenuExit(menu),
                                      child: TextButton(
                                        key: ValueKey(
                                          'portal-menu-${menu.toLowerCase()}',
                                        ),
                                        onPressed: () => onMenuTap(menu),
                                        style: TextButton.styleFrom(
                                          foregroundColor: openMenu == menu
                                              ? _portalLime
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .onSurface,
                                          backgroundColor: Colors.transparent,
                                          minimumSize: const Size(0, 38),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                          textStyle: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              _p(
                                                context,
                                                menu,
                                                _menuAm(menu),
                                              ),
                                            ),
                                            Icon(
                                              openMenu == menu
                                                  ? Icons.keyboard_arrow_up
                                                  : Icons.expand_more,
                                              size: 17,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            ElevatedButton(
                              onPressed: () => _go(context, '/login'),
                              style: _signInStyle,
                              child: Text(_p(context, 'Sign In', 'ግባ')),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );

  static final _signInStyle = ElevatedButton.styleFrom(
    backgroundColor: const Color(0xFF059669),
    foregroundColor: Colors.white,
    minimumSize: const Size(0, 38),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
  );

  void _showMobileMenu(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final menu in const [
              'Subjects',
              'Exams & Prep',
              'User Portals',
              'About',
            ])
              ListTile(
                title: Text(_p(context, menu, _menuAm(menu))),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(context);
                  onMenuTap(menu);
                },
              ),
            ListTile(
              leading: const Icon(Icons.login_rounded),
              title: Text(_p(context, 'Sign In', 'ግባ')),
              onTap: () {
                Navigator.pop(context);
                _go(context, '/login');
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MegaMenu extends StatelessWidget {
  const _MegaMenu({
    super.key,
    required this.title,
    required this.onClose,
    required this.onMouseEnter,
    required this.onMouseExit,
  });

  final String title;
  final VoidCallback onClose;
  final VoidCallback onMouseEnter;
  final ValueChanged<String> onMouseExit;

  @override
  Widget build(BuildContext context) {
    final entries = switch (title) {
      'Subjects' => [
          ('Six Subjects', '/login'),
          ('Textbooks & Reading', '/login'),
          ('Videos & Learning', '/login'),
          ('Explore About SAAMEP', '/about'),
          ('School Apps', '/apps'),
          ('Contact the School', '/contact-us'),
        ],
      'Exams & Prep' => [
          ('Mock Exams', '/login'),
          ('Regional Exams', '/login'),
          ('Exam Preparation', '/about'),
          ('Mobile App', '/apps'),
          ('Study Support', '/contact'),
          ('Contact Us', '/contact-us'),
        ],
      'User Portals' => [
          ('Student Portal', '/login'),
          ('Teacher Dashboard', '/login'),
          ('Parent View-Only', '/login'),
          ('Admin Console', '/login'),
          ('Open Web Portal', '/login'),
          ('Download App', '/apps'),
        ],
      _ => [
          ('About SAAMEP', '/about'),
          ('MAU Community School', '/about'),
          ('Our Apps', '/apps'),
          ('Contact', '/contact'),
          ('Contact Us', '/contact-us'),
          ('Sign In', '/login'),
        ],
    };
    final promo = switch (title) {
      'Subjects' => (
          'All 6 Grade 8 Subjects',
          'Aligned with the Ministry blueprint',
          '6 የ8ኛ ክፍል ትምህርቶች',
          'ከሚኒስቴር ሥርዓተ ትምህርት ጋር የተጣጣመ',
        ),
      'Exams & Prep' => (
          '2015–2019 E.C. Exam Bank',
          'Practice and prepare with confidence',
          'የ2015–2019 ዓ.ም. የፈተና ማህደር',
          'በልበ ሙሉነት ይለማመዱ እና ይዘጋጁ',
        ),
      'User Portals' => (
          '4 Connected User Roles',
          'Role-based access for the school community',
          '4 የተገናኙ የተጠቃሚ ሚናዎች',
          'ለትምህርት ቤቱ ማህበረሰብ በሚና የተመሰረተ መዳረሻ',
        ),
      _ => (
          'MAU Community School',
          'South Wollo · Center 04-2016-MA',
          'የMAU ማህበረሰብ ትምህርት ቤት',
          'ደቡብ ወሎ · ማዕከል 04-2016-MA',
        ),
    };

    return MouseRegion(
      hitTestBehavior: HitTestBehavior.opaque,
      onEnter: (_) => onMouseEnter(),
      onExit: (_) => onMouseExit(title),
      child: Material(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: const BorderRadius.vertical(
          bottom: Radius.circular(12),
        ),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: const Border(
              top: BorderSide(color: Color(0xFF84CC16), width: 2),
            ),
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(12),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1F000000),
                blurRadius: 22,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxWidth < 720;
              final links = Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: List.generate(3, (column) {
                  final chunk = entries.skip(column * 2).take(2);
                  return Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final entry in chunk)
                          _MegaMenuLink(
                            label: _p(
                              context,
                              entry.$1,
                              _menuEntryAm(entry.$1),
                            ),
                            onPressed: () {
                              onClose();
                              _go(context, entry.$2);
                            },
                          ),
                      ],
                    ),
                  );
                }),
              );
              final promoCard = _MegaPromoCard(
                title: _p(context, promo.$1, promo.$3),
                subtitle: _p(context, promo.$2, promo.$4),
              );

              return compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        links,
                        const SizedBox(height: 22),
                        promoCard,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 8, child: links),
                        const SizedBox(width: 24),
                        Expanded(flex: 4, child: promoCard),
                      ],
                    );
            },
          ),
        ),
      ),
    );
  }
}

class _MegaMenuLink extends StatefulWidget {
  const _MegaMenuLink({
    required this.label,
    required this.onPressed,
  });

  final String label;
  final VoidCallback onPressed;

  @override
  State<_MegaMenuLink> createState() => _MegaMenuLinkState();
}

class _MegaMenuLinkState extends State<_MegaMenuLink> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: TextButton(
          onPressed: widget.onPressed,
          style: TextButton.styleFrom(
            alignment: Alignment.centerLeft,
            foregroundColor: _hovered ? _portalLime : _mutedTextColor(context),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            textStyle:
                const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                width: _hovered ? 16 : 10,
                child: Text(
                  '›',
                  style: TextStyle(
                    color: _hovered
                        ? _portalLime
                        : Theme.of(context).colorScheme.outline,
                    fontSize: 18,
                    height: 1,
                  ),
                ),
              ),
              Expanded(child: Text(widget.label)),
            ],
          ),
        ),
      );
}

class _MegaPromoCard extends StatefulWidget {
  const _MegaPromoCard({
    required this.title,
    required this.subtitle,
  });

  final String title;
  final String subtitle;

  @override
  State<_MegaPromoCard> createState() => _MegaPromoCardState();
}

class _MegaPromoCardState extends State<_MegaPromoCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 240,
            width: double.infinity,
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedScale(
                  scale: _hovered ? 1.035 : 1,
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  child: Image.asset(
                    'assets/images/mau_hero.png',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) =>
                        const _EmeraldArtworkFallback(),
                  ),
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Colors.transparent,
                        Color(0xCC064E3B),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: 18,
                  right: 18,
                  bottom: 18,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(
                          color: Color(0xFFE2E8F0),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _SimplePortalHeader extends StatelessWidget {
  const _SimplePortalHeader();

  @override
  Widget build(BuildContext context) => Material(
        elevation: 1,
        color: Theme.of(context).colorScheme.surface,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                const Text(
                  'SAAMEP · MAU',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                Wrap(
                  spacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _HeaderLink(en: 'Apps', am: 'መተግበሪያዎች', route: '/apps'),
                    _HeaderLink(en: 'About', am: 'ስለ እኛ', route: '/about'),
                    _HeaderLink(
                      en: 'Overview',
                      am: 'አጠቃላይ እይታ',
                      route: '/overview',
                    ),
                    _HeaderLink(en: 'Contact', am: 'ያግኙን', route: '/contact'),
                    const _LanguageToggle(utilityStyle: false),
                    const _ThemeToggle(utilityStyle: false),
                    TextButton(
                      onPressed: () => _go(context, '/login'),
                      child: Text(_p(context, 'Sign In', 'ግባ')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}

class _ContactUtilityBar extends StatelessWidget {
  const _ContactUtilityBar();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: _portalGreen,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
        child: SafeArea(
          bottom: false,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                _p(context, 'MAU COMMUNITY SCHOOL', 'መቅደላ አምባ ዩኒቨርሲቲ ት/ቤት'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
              Wrap(
                spacing: 4,
                children: [
                  _UtilityLink(
                    label: _p(context, 'GET ANDROID APP', 'የAndroid መተግበሪያ'),
                    route: '/apps',
                  ),
                  _UtilityLink(
                    label: _p(context, 'SUPPORT', 'ድጋፍ'),
                    route: '/contact',
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}

class _HeaderLink extends StatelessWidget {
  const _HeaderLink({
    required this.en,
    required this.am,
    required this.route,
  });

  final String en;
  final String am;
  final String route;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => _go(context, route),
        child: Text(_p(context, en, am)),
      );
}

class _LanguageToggle extends StatelessWidget {
  const _LanguageToggle({required this.utilityStyle});
  final bool utilityStyle;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<LanguageController>();
    final isAmharic = controller.languageCode == 'am';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton.icon(
          key: const ValueKey('portal-language-toggle'),
          onPressed: () =>
              _setLanguage(context, controller, isAmharic ? 'en' : 'am'),
          style: TextButton.styleFrom(
            foregroundColor: utilityStyle
                ? Colors.white
                : Theme.of(context).colorScheme.onSurface,
            minimumSize: const Size(42, 32),
            padding: const EdgeInsets.symmetric(horizontal: 6),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          icon: const Icon(Icons.language, size: 16),
          label: Text(
            isAmharic ? 'አማርኛ' : 'ENG',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: _p(context, 'Choose language', 'ቋንቋ ይምረጡ'),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 120),
          onSelected: (code) => _setLanguage(context, controller, code),
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'en',
              child: Text(_p(context, 'English', 'እንግሊዝኛ')),
            ),
            const PopupMenuItem(value: 'am', child: Text('አማርኛ')),
          ],
          child: Icon(
            Icons.arrow_drop_down,
            size: 20,
            color: utilityStyle
                ? Colors.white
                : Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }

  Future<void> _setLanguage(
    BuildContext context,
    LanguageController controller,
    String code,
  ) async {
    try {
      await controller.setLanguage(code);
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '${_p(context, 'Could not change language', 'ቋንቋውን መቀየር አልተቻለም')}: $error',
          ),
        ),
      );
    }
  }
}

class _ThemeToggle extends StatelessWidget {
  const _ThemeToggle({required this.utilityStyle});
  final bool utilityStyle;

  @override
  Widget build(BuildContext context) {
    final appearance = context.watch<AppearanceProvider>();
    return SizedBox(
      width: 32,
      height: 32,
      child: IconButton(
        key: const ValueKey('portal-theme-toggle'),
        tooltip:
            _p(context, 'Toggle light or dark theme', 'ብርሃን ወይም ጨለማ ገጽታ ቀይር'),
        onPressed: () async {
          try {
            await appearance.setDarkMode(!appearance.darkMode);
          } catch (error) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${_p(context, 'Could not save theme preference', 'የገጽታ ምርጫውን ማስቀመጥ አልተቻለም')}: $error',
                ),
              ),
            );
          }
        },
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints.tightFor(width: 32, height: 32),
        color: utilityStyle ? Colors.white : null,
        icon: Icon(
          appearance.darkMode
              ? Icons.light_mode_rounded
              : Icons.dark_mode_rounded,
          size: 19,
        ),
      ),
    );
  }
}

class _UtilityLink extends StatelessWidget {
  const _UtilityLink({required this.label, required this.route});
  final String label;
  final String route;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => _go(context, route),
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
        child: Text(label),
      );
}

class PublicPortalFooter extends StatelessWidget {
  const PublicPortalFooter({super.key});

  @override
  Widget build(BuildContext context) {
    const groups = [
      ('Online Services', ['Web Portal', 'Mobile App', 'About SAAMEP']),
      ('Student Prep', ['Six Subjects', 'Mock Exams', 'Regional Exams']),
      ('Teachers', ['Teacher Dashboard', 'Learning Resources', 'Sign In']),
      ('Parents', ['Parent View-Only', 'Student Progress', 'Sign In']),
      ('Support & App', ['Contact Us', 'Android APK', 'Email Support']),
      ('Administration', ['Admin Console', 'School', 'Center Code']),
    ];
    return Container(
      color: const Color(0xFF5A5B5E),
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 38, 22, 20),
      child: Column(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 1000
                    ? 6
                    : constraints.maxWidth >= 650
                        ? 3
                        : 2;
                return GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: groups.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 20,
                    mainAxisExtent: 152,
                  ),
                  itemBuilder: (context, index) {
                    final group = groups[index];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _p(context, group.$1, _footerTitleAm(group.$1)),
                          style: const TextStyle(
                            color: _footerLime,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 10),
                        for (final item in group.$2)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: InkWell(
                              onTap: () => _footerRoute(context, item),
                              child: Text(
                                _p(context, item, _footerItemAm(item)),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          const Divider(color: Colors.white24, height: 28),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 16,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                TextButton.icon(
                  onPressed: () => _go(context, '/apps'),
                  icon: const Icon(Icons.download_rounded, color: _footerLime),
                  label: Text(
                    _p(context, 'Download SAAMEP APK', 'የሳአምኢፕ APK ያውርዱ'),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
                Text(
                  '$_portalPhone   ·   $_portalEmail',
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _footerRoute(BuildContext context, String label) {
    final route = switch (label) {
      'About SAAMEP' || 'School' => '/about',
      'Mobile App' || 'Android APK' => '/apps',
      'Contact Us' || 'Email Support' => '/contact-us',
      _ => '/login',
    };
    _go(context, route);
  }
}

class _SectionFrame extends StatelessWidget {
  const _SectionFrame({required this.child, this.background});
  final Widget child;
  final Color? background;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: background,
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 48),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1240),
            child: child,
          ),
        ),
      );
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.eyebrow, required this.title});
  final String eyebrow;
  final String title;

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow,
            style: const TextStyle(
              color: _portalGreen,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
        ],
      );
}

class _Eyebrow extends StatelessWidget {
  const _Eyebrow(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: const TextStyle(
          color: _portalGreen,
          fontSize: 12,
          letterSpacing: .9,
          fontWeight: FontWeight.w900,
        ),
      );
}

class _HeroArtwork extends StatelessWidget {
  const _HeroArtwork();

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 250,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: Image.asset(
            'assets/images/mau_hero.png',
            height: 250,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) =>
                const _EmeraldArtworkFallback(),
          ),
        ),
      );
}

class _EmeraldArtworkFallback extends StatelessWidget {
  const _EmeraldArtworkFallback();

  @override
  Widget build(BuildContext context) => Container(
        height: 250,
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF059669),
              Color(0xFF10B981),
              Color(0xFF0F766E),
            ],
          ),
        ),
        child: const Center(
          child: Icon(
            Icons.local_library_rounded,
            color: Colors.white,
            size: 58,
          ),
        ),
      );
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.subject,
    required this.onTap,
  });
  final _PortalSubject subject;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isAmharic = AppLocalizations.of(context).isAmharic;
    return Card(
      margin: EdgeInsets.zero,
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFFE2E8F0)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isAmharic ? subject.amharicName : subject.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_outward_rounded,
                    color: Color(0xFF059669),
                    size: 17,
                  ),
                ],
              ),
              if (!isAmharic && subject.name != subject.amharicName)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    subject.amharicName,
                    style: TextStyle(
                      color: _mutedTextColor(context),
                      fontSize: 10,
                    ),
                  ),
                ),
              const SizedBox(height: 5),
              Text(
                subject.code,
                style: const TextStyle(
                  color: Color(0xFF059669),
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .5,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                '${_p(context, 'Tr.', 'መምህር')} ${subject.teacher}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: _mutedTextColor(context),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                isAmharic
                    ? '6 ምዕራፎች · ${subject.items} ንጥሎች'
                    : '6 Chapters · ${subject.items} Items',
                style: TextStyle(
                  color: _mutedTextColor(context),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptySearchResult extends StatelessWidget {
  const _EmptySearchResult({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(text, textAlign: TextAlign.center),
        ),
      );
}

class _AboutCard extends StatelessWidget {
  const _AboutCard({
    required this.width,
    required this.icon,
    required this.title,
    required this.body,
  });

  final double width;
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: width,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Card(
              margin: const EdgeInsets.only(top: 24),
              color: Theme.of(context).colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 58, 24, 26),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      body,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                            height: 1.55,
                            color:
                                Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 16,
              top: 0,
              child: CircleAvatar(
                radius: 25,
                backgroundColor: _portalGreen,
                child: Icon(icon, color: Colors.white),
              ),
            ),
          ],
        ),
      );
}

class _PortalCardData {
  const _PortalCardData({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

class _PortalCard extends StatelessWidget {
  const _PortalCard({
    required this.icon,
    required this.title,
    required this.description,
  });
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => _go(context, '/login'),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, color: _portalGreen, size: 20),
                const SizedBox(height: 8),
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: _mutedTextColor(context),
                    fontSize: 12,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
}

class _ContactLine extends StatelessWidget {
  const _ContactLine({
    required this.icon,
    required this.title,
    required this.value,
  });
  final IconData icon;
  final String title;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: _portalGreen),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 3),
                  SelectableText(value),
                ],
              ),
            ),
          ],
        ),
      );
}

class _CornerAccents extends StatelessWidget {
  const _CornerAccents();

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: ClipPath(
                clipper: _CornerClipper(topLeft: true),
                child: Container(
                  width: 150,
                  height: 150,
                  color: const Color(0xFFDBF4E3),
                ),
              ),
            ),
            Align(
              alignment: Alignment.bottomRight,
              child: ClipPath(
                clipper: _CornerClipper(topLeft: false),
                child: Container(
                  width: 170,
                  height: 170,
                  color: const Color(0xFFE1EDFF),
                ),
              ),
            ),
          ],
        ),
      );
}

class _CornerClipper extends CustomClipper<Path> {
  const _CornerClipper({required this.topLeft});
  final bool topLeft;

  @override
  Path getClip(Size size) {
    final path = Path();
    if (topLeft) {
      path
        ..moveTo(0, 0)
        ..lineTo(size.width, 0)
        ..lineTo(0, size.height)
        ..close();
    } else {
      path
        ..moveTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..lineTo(size.width, 0)
        ..close();
    }
    return path;
  }

  @override
  bool shouldReclip(_CornerClipper oldClipper) => oldClipper.topLeft != topLeft;
}

String _menuAm(String value) => switch (value) {
      'Subjects' => 'ትምህርቶች',
      'Exams & Prep' => 'ፈተናና ዝግጅት',
      'User Portals' => 'የተጠቃሚ ፖርታሎች',
      _ => 'ስለ እኛ',
    };

String _menuEntryAm(String value) => switch (value) {
      'Six Subjects' => 'ስድስቱ ትምህርቶች',
      'Textbooks & Reading' => 'መጽሐፍትና ንባብ',
      'Videos & Learning' => 'ቪዲዮዎችና ትምህርት',
      'Explore About SAAMEP' => 'ስለ ሳአምኢፕ ይመልከቱ',
      'School Apps' || 'Mobile App' || 'Download App' => 'የትምህርት ቤት መተግበሪያ',
      'Contact the School' || 'Contact Us' => 'ትምህርት ቤቱን ያግኙ',
      'Mock Exams' => 'የልምምድ ፈተናዎች',
      'Regional Exams' => 'ክልላዊ ፈተናዎች',
      'Exam Preparation' => 'የፈተና ዝግጅት',
      'Study Support' => 'የጥናት ድጋፍ',
      'Student Portal' => 'የተማሪ ፖርታል',
      'Teacher Dashboard' => 'የመምህር ዳሽቦርድ',
      'Parent View-Only' => 'የወላጅ እይታ',
      'Admin Console' => 'የአስተዳዳሪ መቆጣጠሪያ',
      'Open Web Portal' => 'የድር ፖርታሉን ይክፈቱ',
      'About SAAMEP' => 'ስለ ሳአምኢፕ',
      'MAU Community School' => 'መቅደላ አምባ ዩኒቨርሲቲ ት/ቤት',
      'Our Apps' => 'መተግበሪያዎቻችን',
      'Contact' => 'ያግኙን',
      'Sign In' => 'ግባ',
      _ => value,
    };

String _footerTitleAm(String value) => switch (value) {
      'Online Services' => 'የመስመር ላይ አገልግሎቶች',
      'Student Prep' => 'የተማሪ ዝግጅት',
      'Teachers' => 'መምህራን',
      'Parents' => 'ወላጆች',
      'Support & App' => 'ድጋፍና መተግበሪያ',
      _ => 'አስተዳደር',
    };

String _footerItemAm(String value) => switch (value) {
      'Web Portal' => 'የድር ፖርታል',
      'Mobile App' || 'Android APK' => 'የሞባይል መተግበሪያ',
      'About SAAMEP' => 'ስለ ሳአምኢፕ',
      'Six Subjects' => 'ስድስቱ ትምህርቶች',
      'Mock Exams' => 'የልምምድ ፈተናዎች',
      'Regional Exams' => 'ክልላዊ ፈተናዎች',
      'Teacher Dashboard' => 'የመምህር ዳሽቦርድ',
      'Learning Resources' => 'የትምህርት ሀብቶች',
      'Parent View-Only' => 'የወላጅ እይታ',
      'Student Progress' => 'የተማሪ እድገት',
      'Contact Us' || 'Email Support' => 'ያግኙን',
      'Admin Console' => 'የአስተዳዳሪ መቆጣጠሪያ',
      'School' => 'ትምህርት ቤት',
      'Center Code' => 'የማዕከል ኮድ',
      'Sign In' => 'ግባ',
      _ => value,
    };
