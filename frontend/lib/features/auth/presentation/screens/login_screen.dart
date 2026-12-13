import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_localizations.dart';
import '../../../../core/localization/language_controller.dart';
import '../../../../core/theme/appearance_provider.dart';
import '../../domain/entities/auth_user_entity.dart';
import '../navigation/user_role_presentation.dart';
import '../providers/auth_provider.dart';

class _LoginRoleStyle {
  const _LoginRoleStyle(this.gradient);

  final List<Color> gradient;
  Color get accent => gradient.first;
}

_LoginRoleStyle _loginRoleStyle(UserRole role) => switch (role) {
      UserRole.student => const _LoginRoleStyle([
          Color(0xFF65A30D),
          Color(0xFF059669),
          Color(0xFF0F766E),
        ]),
      UserRole.teacher => const _LoginRoleStyle([
          Color(0xFF0284C7),
          Color(0xFF0D9488),
        ]),
      UserRole.parent => const _LoginRoleStyle([
          Color(0xFF059669),
          Color(0xFF65A30D),
        ]),
      UserRole.admin => const _LoginRoleStyle([
          Color(0xFFD97706),
          Color(0xFF059669),
        ]),
    };

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  late final TextEditingController _usernameController;
  late final TextEditingController _passwordController;
  bool _rememberMe = false;

  @override
  void initState() {
    super.initState();
    final auth = context.read<AuthProvider>();
    _usernameController = TextEditingController(text: auth.username);
    _passwordController = TextEditingController(text: auth.password);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final provider = context.read<AuthProvider>();
    final user = await provider.login();
    if (!mounted || user == null) return;
    Navigator.of(context).pushReplacementNamed(user.role.routeName);
  }

  @override
  Widget build(BuildContext context) {
    final selectedRole = context.select<AuthProvider, UserRole>(
      (auth) => auth.selectedRole,
    );
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF020617) : const Color(0xFFF0FDF4),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const _LoginUtilityBar(),
            const _LoginBrandBar(),
            Expanded(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 450),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: dark
                              ? const [
                                  Color(0xFF020617),
                                  Color(0xFF0F172A),
                                ]
                              : const [
                                  Color(0xFFF0FDF4),
                                  Color(0xFFF8FAFC),
                                  Color(0xFFF7FEE7),
                                ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -90,
                    right: -85,
                    child: _AmbientCircle(
                      color: _loginRoleStyle(selectedRole).accent,
                      size: 300,
                    ),
                  ),
                  Positioned(
                    bottom: 60,
                    left: -100,
                    child: _AmbientCircle(
                      color: _loginRoleStyle(selectedRole).gradient.last,
                      size: 340,
                    ),
                  ),
                  SingleChildScrollView(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 28,
                          ),
                          child: Center(
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 1180),
                              child: Column(
                                children: [
                                  Center(
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 520,
                                      ),
                                      child: _signInCard(
                                        context,
                                        selectedRole,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 30),
                                  _demoLogins(context),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const _LoginFooter(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _signInCard(BuildContext context, UserRole role) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final roleStyle = _loginRoleStyle(role);
    return Card(
      elevation: 12,
      color: colors.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 240),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: roleStyle.accent.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: roleStyle.accent.withValues(alpha: .3),
                  ),
                ),
                child: Text(
                  context.tr('Mekdela Amba University Community School'),
                  style: TextStyle(
                    color: roleStyle.accent,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 17),
            Text(
              _loginText(
                context,
                'Sign In to Your Account',
                'ወደ መለያዎ ይግቡ',
              ),
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              _loginText(
                context,
                'Secure access for the MAU Grade 8 community',
                'ለMAU የ8ኛ ክፍል ማህበረሰብ ደህንነቱ የተጠበቀ መዳረሻ',
              ),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
            if (context.select<AuthProvider, bool>(
              (auth) => auth.isDemoMode,
            ))
              Padding(
                padding: const EdgeInsets.only(top: 14),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colors.tertiaryContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    context.tr(
                      'LOCAL DEMO MODE — choose a role or quick-launch an actor. Changes are saved only in this browser/device, not the shared database.',
                    ),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onTertiaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 20),
            _LoginRoleTabs(
              onRoleSelected: (role) {
                final auth = context.read<AuthProvider>();
                auth.setSelectedRole(role);
                _syncCredentials(auth);
              },
            ),
            const SizedBox(height: 20),
            Consumer<AuthProvider>(
              builder: (context, auth, _) {
                final accent = _loginRoleStyle(auth.selectedRole).accent;
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, .04),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: TextField(
                    key: ValueKey(auth.selectedRole),
                    controller: _usernameController,
                    textInputAction: TextInputAction.next,
                    autocorrect: false,
                    onChanged: auth.setUsername,
                    decoration: InputDecoration(
                      labelText: _identifierLabel(context, auth.selectedRole),
                      hintText: _identifierHint(context, auth.selectedRole),
                      prefixIcon: Icon(
                        Icons.person_outline_rounded,
                        color: accent,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide(
                          color: colors.outlineVariant,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide(color: accent, width: 2),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 14),
            Consumer<AuthProvider>(
              builder: (context, auth, _) {
                final accent = _loginRoleStyle(auth.selectedRole).accent;
                return TextField(
                  controller: _passwordController,
                  obscureText: auth.obscurePassword,
                  onChanged: auth.setPassword,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: context.tr('Password'),
                    hintText: context.tr('PASSWORD.'),
                    prefixIcon: Icon(
                      Icons.lock_outline_rounded,
                      color: accent,
                    ),
                    suffixIcon: IconButton(
                      tooltip: auth.obscurePassword
                          ? context.tr('Show password')
                          : context.tr('Hide password'),
                      onPressed: auth.togglePasswordVisibility,
                      icon: Icon(
                        auth.obscurePassword
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(
                        color: colors.outlineVariant,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: accent, width: 2),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 9),
            Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 30,
                      height: 40,
                      child: Checkbox(
                        value: _rememberMe,
                        activeColor: roleStyle.accent,
                        onChanged: (value) =>
                            setState(() => _rememberMe = value ?? false),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _loginText(context, 'Remember me', 'አስታውሰኝ'),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () =>
                        Navigator.pushNamed(context, '/forgot-password'),
                    child: Text(context.tr('Forgot Password?')),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Consumer<AuthProvider>(
              builder: (context, auth, _) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (auth.errorMessage != null)
                    _LiveMessage(auth.errorMessage!, color: colors.error),
                  if (auth.statusMessage != null)
                    _LiveMessage(auth.statusMessage!, color: colors.primary),
                  _GradientSignInButton(
                    isLoading: auth.isLoading,
                    onPressed: auth.isLoading ? null : _submit,
                    role: auth.selectedRole,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text(context.tr("Don't have an account? ")),
                TextButton(
                  onPressed: () => Navigator.pushNamed(context, '/signup'),
                  child: Text(context.tr('Register here')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _demoLogins(BuildContext context) => Consumer<AuthProvider>(
        builder: (context, auth, _) {
          if (!auth.isDemoMode && !kDebugMode) {
            return const SizedBox.shrink();
          }
          final theme = Theme.of(context);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Divider()),
                  Flexible(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.surface,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Theme.of(context).colorScheme.outlineVariant,
                        ),
                      ),
                      child: Text(
                        _loginText(
                          context,
                          '⚡ OR 1-CLICK INSTANT DEMO LOGIN',
                          '⚡ ወይም በ1 ጠቅታ የሙከራ መግቢያ',
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: .25,
                        ),
                      ),
                    ),
                  ),
                  const Expanded(child: Divider()),
                ],
              ),
              const SizedBox(height: 7),
              Text(
                context.tr('Quick Demo Login (MAU Community School)'),
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (kDebugMode && !auth.isDemoMode)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    context.tr(
                      'Local demo sign-in is disabled. Launch with SAAMEP_DEMO_MODE=true to enable it.',
                    ),
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 1000
                      ? 4
                      : constraints.maxWidth >= 560
                          ? 2
                          : 1;
                  return GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: UserRole.values.length,
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      mainAxisExtent: 142,
                    ),
                    itemBuilder: (context, index) {
                      final role = UserRole.values[index];
                      final credentials = AuthProvider.demoCredentialsFor(role);
                      final label = switch (role) {
                        UserRole.student => 'Demo Student',
                        UserRole.teacher => 'Demo Teacher',
                        UserRole.parent => 'Demo Parent',
                        UserRole.admin => 'Demo Admin',
                      };
                      final code = switch (role) {
                        UserRole.student => 'Sec 8B',
                        UserRole.teacher => '145 Roster',
                        UserRole.parent => 'MULUAKEN_A_T',
                        UserRole.admin => 'Center 04',
                      };
                      return Tooltip(
                        message:
                            '${context.tr('Username:')} ${credentials.$1}\n'
                            '${context.tr('Password')}: ${credentials.$2}',
                        child: _LoginDemoCard(
                          role: role,
                          label: context.tr(label),
                          code: code,
                          enabled: !auth.isLoading && auth.isDemoMode,
                          onPressed: () => _launchDemo(role),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          );
        },
      );

  String _identifierLabel(BuildContext context, UserRole role) {
    final (english, amharic) = switch (role) {
      UserRole.student => ('Candidate ID / Email', 'የተማሪ መታወቂያ / ኢሜይል'),
      UserRole.teacher => ('Teacher ID', 'የመምህር መታወቂያ'),
      UserRole.parent => ('Parent Link Code', 'የወላጅ ማገናኛ ኮድ'),
      UserRole.admin => ('Admin Email', 'የአስተዳዳሪ ኢሜይል'),
    };
    return AppLocalizations.of(context).content(english, amharic);
  }

  String _identifierHint(BuildContext context, UserRole role) {
    final (english, amharic) = switch (role) {
      UserRole.student => (
          'Enter candidate ID or email',
          'የተወዳዳሪ መታወቂያ ወይም ኢሜይል ያስገቡ'
        ),
      UserRole.teacher => ('Enter teacher ID', 'የመምህር መታወቂያ ያስገቡ'),
      UserRole.parent => ('Enter parent link code', 'የወላጅ ማገናኛ ኮድ ያስገቡ'),
      UserRole.admin => ('Enter admin email', 'የአስተዳዳሪ ኢሜይል ያስገቡ'),
    };
    return AppLocalizations.of(context).content(english, amharic);
  }

  void _syncCredentials(AuthProvider auth) {
    _usernameController.text = auth.username;
    _passwordController.text = auth.password;
  }

  Future<void> _launchDemo(UserRole role) async {
    final auth = context.read<AuthProvider>();
    auth.setSelectedRole(role);
    _syncCredentials(auth);
    await _submit();
  }
}

class _LoginRoleTabs extends StatelessWidget {
  const _LoginRoleTabs({required this.onRoleSelected});

  final ValueChanged<UserRole> onRoleSelected;

  static const _roles = UserRole.values;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Consumer<AuthProvider>(
      builder: (context, auth, _) => LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / _roles.length;
          final selectedIndex = _roles.indexOf(auth.selectedRole);
          return Container(
            height: 48,
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest.withValues(alpha: .55),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  left: selectedIndex * tabWidth + 3,
                  top: 3,
                  bottom: 3,
                  width: tabWidth - 6,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: _loginRoleStyle(auth.selectedRole).gradient,
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                ),
                Row(
                  children: _roles.map((role) {
                    final selected = auth.selectedRole == role;
                    return Expanded(
                      child: Semantics(
                        selected: selected,
                        button: true,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(11),
                          onTap: () => onRoleSelected(role),
                          child: Center(
                            child: Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  context.tr(role.label),
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : colors.onSurface,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AmbientCircle extends StatelessWidget {
  const _AmbientCircle({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                color.withValues(alpha: .12),
                color.withValues(alpha: .035),
                color.withValues(alpha: 0),
              ],
              stops: const [0, .62, 1],
            ),
          ),
        ),
      );
}

class _LoginUtilityBar extends StatelessWidget {
  const _LoginUtilityBar();

  @override
  Widget build(BuildContext context) {
    final language = context.watch<LanguageController?>();
    final languageCode =
        language?.languageCode ?? AppLocalizations.of(context).languageCode;
    final appearance = context.watch<AppearanceProvider?>();
    final links = Wrap(
      spacing: 2,
      runSpacing: 0,
      children: [
        _UtilityTextLink(
          label: '← ${_loginText(context, 'APP PORTAL', 'የመተግበሪያ ፖርታል')}',
          onPressed: () => Navigator.of(context)
              .pushNamedAndRemoveUntil('/portal/overview', (_) => false),
        ),
        _UtilityTextLink(
          label: _loginText(context, 'GET ANDROID APP', 'የAndroid መተግበሪያ'),
          onPressed: () => Navigator.pushNamed(context, '/portal/apps'),
        ),
        _UtilityTextLink(
          label: _loginText(context, 'SUPPORT', 'ድጋፍ'),
          onPressed: () => Navigator.pushNamed(context, '/portal/contact-us'),
        ),
      ],
    );
    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        PopupMenuButton<String>(
          key: const ValueKey('login-language-dropdown'),
          tooltip: _loginText(context, 'Language', 'ቋንቋ'),
          onSelected: (code) {
            if (language != null) {
              unawaited(_setLanguage(context, language, code));
            }
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'en',
              child: Text(
                'ENG',
                style: TextStyle(
                  fontWeight:
                      languageCode == 'en' ? FontWeight.w800 : FontWeight.w400,
                ),
              ),
            ),
            PopupMenuItem(
              value: 'am',
              child: Text(
                'አማርኛ',
                style: TextStyle(
                  fontWeight:
                      languageCode == 'am' ? FontWeight.w800 : FontWeight.w400,
                ),
              ),
            ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  languageCode == 'am' ? 'አማርኛ' : 'ENG',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Icon(Icons.arrow_drop_down,
                    color: Colors.white, size: 18),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: _loginText(context, 'Toggle dark theme', 'ጨለማ ገጽታ ቀይር'),
          onPressed: appearance == null
              ? null
              : () => unawaited(
                    _toggleTheme(context, appearance),
                  ),
          icon: Icon(
            appearance?.darkMode == true
                ? Icons.light_mode_rounded
                : Icons.dark_mode_rounded,
            color: Colors.white,
            size: 19,
          ),
          constraints: const BoxConstraints.tightFor(width: 34, height: 34),
          padding: EdgeInsets.zero,
        ),
      ],
    );

    return Container(
      width: double.infinity,
      height: 44,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF65A30D), Color(0xFF059669), Color(0xFF0F766E)],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              children: [
                Expanded(
                  child: FittedBox(
                    alignment: Alignment.centerLeft,
                    fit: BoxFit.scaleDown,
                    child: links,
                  ),
                ),
                controls,
              ],
            ),
          ),
        ),
      ),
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
            '${_loginText(context, 'Could not change language', 'ቋንቋውን መቀየር አልተቻለም')}: $error',
          ),
        ),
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
            '${_loginText(context, 'Could not save theme preference', 'የገጽታ ምርጫውን ማስቀመጥ አልተቻለም')}: $error',
          ),
        ),
      );
    }
  }
}

class _UtilityTextLink extends StatelessWidget {
  const _UtilityTextLink({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            letterSpacing: .35,
          ),
        ),
        child: Text(label),
      );
}

class _LoginBrandBar extends StatelessWidget {
  const _LoginBrandBar();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
              height: 64,
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF65A30D), Color(0xFF059669)],
                      ),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: const Text(
                      'MA',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _loginText(
                            context,
                            'Mekdela Amba Community School',
                            'መቅደላ አምባ ማህበረሰብ ትምህርት ቤት',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Text(
                          _loginText(
                            context,
                            'Grade 8 Ministry Exam Prep · Center 04-2016-MA',
                            'የ8ኛ ክፍል የሚኒስቴር ፈተና · ማዕከል 04-2016-MA',
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 9,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TextButton(
                    onPressed: () =>
                        Navigator.of(context).pushNamedAndRemoveUntil(
                      '/portal/overview',
                      (_) => false,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF047857),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      minimumSize: const Size(0, 38),
                    ),
                    child: Text(
                      _loginText(context, 'Overview', 'አጠቃላይ እይታ'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LoginFooter extends StatelessWidget {
  const _LoginFooter();

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        color: const Color(0xFF5A5B5E),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1180),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 8,
              children: [
                TextButton.icon(
                  onPressed: () =>
                      Navigator.of(context).pushNamedAndRemoveUntil(
                    '/portal/overview',
                    (_) => false,
                  ),
                  icon: const Icon(Icons.arrow_back_rounded, size: 17),
                  label: Text(
                    _loginText(
                      context,
                      'Back to SAAMEP Overview',
                      'ወደ ሳአምኢፕ መነሻ ተመለስ',
                    ),
                  ),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                ),
                Text(
                  _loginText(
                    context,
                    'Mekdela Amba University Community School · Grade 8',
                    'መቅደላ አምባ ዩኒቨርሲቲ ማህበረሰብ ት/ቤት · 8ኛ ክፍል',
                  ),
                  style: const TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      );
}

class _LoginDemoCard extends StatefulWidget {
  const _LoginDemoCard({
    required this.role,
    required this.label,
    required this.code,
    required this.enabled,
    required this.onPressed,
  });

  final UserRole role;
  final String label;
  final String code;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  State<_LoginDemoCard> createState() => _LoginDemoCardState();
}

class _LoginDemoCardState extends State<_LoginDemoCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final style = _loginRoleStyle(widget.role);
    final theme = Theme.of(context);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered && widget.enabled ? 1.025 : 1,
        duration: const Duration(milliseconds: 170),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 170),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _hovered ? style.accent : theme.colorScheme.outlineVariant,
              width: _hovered ? 1.5 : 1,
            ),
            boxShadow: _hovered
                ? [
                    BoxShadow(
                      color: style.accent.withValues(alpha: .12),
                      blurRadius: 16,
                      offset: const Offset(0, 7),
                    ),
                  ]
                : const [],
          ),
          child: OutlinedButton(
            onPressed: widget.enabled ? widget.onPressed : null,
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.all(11),
              side: BorderSide.none,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: style.gradient),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _roleIconForCard(widget.role),
                    color: Colors.white,
                    size: 20,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  constraints: const BoxConstraints(maxWidth: 140),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: style.accent.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    widget.code,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: style.accent,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

IconData _roleIconForCard(UserRole role) => switch (role) {
      UserRole.student => Icons.school_outlined,
      UserRole.teacher => Icons.cast_for_education_outlined,
      UserRole.parent => Icons.family_restroom_outlined,
      UserRole.admin => Icons.admin_panel_settings_outlined,
    };

class _GradientSignInButton extends StatefulWidget {
  const _GradientSignInButton({
    required this.isLoading,
    required this.onPressed,
    required this.role,
  });

  final bool isLoading;
  final VoidCallback? onPressed;
  final UserRole role;

  @override
  State<_GradientSignInButton> createState() => _GradientSignInButtonState();
}

class _GradientSignInButtonState extends State<_GradientSignInButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final style = _loginRoleStyle(widget.role);
    final role = _roleDisplayName(context, widget.role);
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: AnimatedScale(
        scale: _hovered && widget.onPressed != null ? 1.015 : 1,
        duration: const Duration(milliseconds: 150),
        child: SizedBox(
          height: 56,
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(16),
            child: Ink(
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: style.gradient),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: style.accent.withValues(alpha: .23),
                    blurRadius: 16,
                    offset: const Offset(0, 7),
                  ),
                ],
              ),
              child: InkWell(
                onTap: widget.onPressed,
                onHighlightChanged: (value) => setState(() => _hovered = value),
                borderRadius: BorderRadius.circular(16),
                child: Center(
                  child: widget.isLoading
                      ? const SizedBox.square(
                          dimension: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _loginText(
                                context,
                                'Sign In as $role',
                                'እንደ $role ይግቡ',
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                height: 1.1,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              context.tr('Login'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _loginText(BuildContext context, String english, String amharic) =>
    AppLocalizations.of(context).content(english, amharic);

String _roleDisplayName(BuildContext context, UserRole role) {
  final (english, amharic) = switch (role) {
    UserRole.student => ('Student', 'ተማሪ'),
    UserRole.teacher => ('Teacher', 'መምህር'),
    UserRole.parent => ('Parent', 'ወላጅ'),
    UserRole.admin => ('Admin', 'አስተዳዳሪ'),
  };
  return _loginText(context, english, amharic);
}

class _LiveMessage extends StatelessWidget {
  const _LiveMessage(this.message, {required this.color});

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Semantics(
          liveRegion: true,
          child: Text(
            context.tr(message),
            textAlign: TextAlign.center,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
        ),
      );
}
