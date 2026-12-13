import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/localization/app_localizations.dart';
import '../features/auth/domain/entities/auth_user_entity.dart';
import '../features/auth/presentation/navigation/user_role_presentation.dart';
import '../features/auth/presentation/providers/auth_provider.dart';
import '../features/auth/presentation/screens/forgot_password_screen.dart';
import '../features/auth/presentation/screens/credential_setup_screen.dart';
import '../features/auth/presentation/screens/login_screen.dart';
import '../features/auth/presentation/screens/signup_screen.dart';
import '../features/demo/presentation/demo_dashboard.dart';
import '../features/demo/presentation/providers/demo_provider.dart';
import '../features/admin/presentation/screens/admin_panel_screen.dart';
import '../features/admin/presentation/providers/admin_provider.dart';
import '../features/learning/presentation/learning_dashboard.dart';
import '../features/learning/presentation/providers/learning_provider.dart';
import '../features/public_portal/public_portal.dart';
import '../features/public_portal/public_portal_shell.dart';

class AppRouter {
  const AppRouter._();

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    switch (settings.name) {
      case '/about':
      case '/apps':
      case '/overview':
      case '/contact':
      case '/contact-us':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => PublicPortalShell(path: settings.name!),
        );
      case '/portal/overview':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const AuthGate(),
        );
      case '/portal/about':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const PublicPortalAboutScreen(),
        );
      case '/portal/apps':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const PublicPortalAppsScreen(),
        );
      case '/portal/contact':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const PublicPortalContactScreen(),
        );
      case '/portal/contact-us':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const PublicPortalContactUsScreen(),
        );
      case '/signup':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const SignupScreen(),
        );
      case '/forgot-password':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const ForgotPasswordScreen(),
        );
      case '/login':
        return MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const LoginScreen(),
        );
      default:
        for (final role in UserRole.values) {
          if (settings.name == role.routeName) {
            return MaterialPageRoute<void>(
              settings: settings,
              builder: (_) => _AuthorizedRoleRoute(role: role),
            );
          }
        }
        return null;
    }
  }
}

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final Future<AuthUserEntity?> _session;

  @override
  void initState() {
    super.initState();
    _session = context.read<AuthProvider>().restoreSession();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AuthUserEntity?>(
      future: _session,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return const _SessionRestoreError();
        }
        final user = snapshot.data;
        if (user == null || user.status != AccountStatus.active) {
          return const PublicPortalOverviewScreen(initialPage: 'overview');
        }
        return RoleDashboardScreen(role: user.role);
      },
    );
  }
}

class RoleDashboardScreen extends StatelessWidget {
  const RoleDashboardScreen({super.key, required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    if (auth.user?.mustChangePassword == true) {
      return const CredentialSetupScreen();
    }
    final demoProvider = context.read<DemoProvider?>();
    if (role == UserRole.admin) {
      return _adminDashboard(context);
    }
    if (demoProvider != null) {
      return DemoActorDashboard(role: role);
    }
    if (context.read<LearningProvider?>() != null) {
      return LearningDashboardScreen(role: role);
    }
    return const _LearningConfigurationError();
  }
}

class _LearningConfigurationError extends StatelessWidget {
  const _LearningConfigurationError();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(context.tr('Learning Dashboard'))),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 44),
                const SizedBox(height: 12),
                Text(
                  context.tr(
                    'The learning service is not configured for this session. '
                    'Use local demo mode or configure the authenticated API.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.of(context)
                      .pushNamedAndRemoveUntil('/login', (_) => false),
                  child: Text(context.tr('Return to sign in')),
                ),
              ],
            ),
          ),
        ),
      );
}

class _AuthorizedRoleRoute extends StatelessWidget {
  const _AuthorizedRoleRoute({required this.role});

  final UserRole role;

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user;
    if (user == null ||
        user.status != AccountStatus.active ||
        user.role != role) {
      return const LoginScreen();
    }
    if (role == UserRole.admin) {
      return _adminDashboard(context);
    }
    return RoleDashboardScreen(role: role);
  }
}

Widget _adminDashboard(BuildContext context) {
  if (context.watch<AuthProvider>().user?.mustChangePassword == true) {
    return const CredentialSetupScreen();
  }
  if (context.read<AdminProvider?>() != null) {
    return const AdminPanelScreen();
  }
  return const _AdminConfigurationError();
}

class _AdminConfigurationError extends StatelessWidget {
  const _AdminConfigurationError();

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(context.tr('System Admin Dashboard')),
          leading: IconButton(
            tooltip: context.tr('Back to sign in'),
            onPressed: () => Navigator.of(context)
                .pushNamedAndRemoveUntil('/login', (_) => false),
            icon: const Icon(Icons.arrow_back),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_outlined, size: 48),
                const SizedBox(height: 12),
                Text(
                  context.tr(
                    'The Admin data provider is not configured. '
                    'Set up the Admin API or use local demo mode.',
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: () => Navigator.of(context)
                      .pushNamedAndRemoveUntil('/login', (_) => false),
                  child: Text(context.tr('Return to sign in')),
                ),
              ],
            ),
          ),
        ),
      );
}

class _SessionRestoreError extends StatelessWidget {
  const _SessionRestoreError();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                context.tr(
                  'Could not restore your previous session. Please sign in.',
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).pushReplacement(
                  MaterialPageRoute<void>(
                    builder: (_) => const LoginScreen(),
                  ),
                ),
                child: Text(context.tr('Go to Login')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
