import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_localizations.dart';
import '../providers/auth_provider.dart';

class ForgotPasswordScreen extends StatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _username = TextEditingController();
  final _answer = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void dispose() {
    _username.dispose();
    _answer.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: Text(context.tr('Forgot Password?'))),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Consumer<AuthProvider>(
                    builder: (context, auth, _) => Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.school_rounded,
                            size: 44, color: colors.primary),
                        const SizedBox(height: 8),
                        Text(
                          '${context.tr('SAAMEP')} · '
                          '${context.tr('MAU Community School')}',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 20),
                        TextField(
                          controller: _username,
                          autocorrect: false,
                          decoration: InputDecoration(
                            labelText: context.tr('Username'),
                            prefixIcon: Icon(Icons.person_outline),
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: auth.isLoading
                              ? null
                              : () => auth.loadRecoveryQuestion(_username.text),
                          child: Text(context.tr('Get Security Question')),
                        ),
                        if (auth.recoveryQuestion != null) ...[
                          const SizedBox(height: 16),
                          Text(
                            context.tr(auth.recoveryQuestion!),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _answer,
                            decoration: InputDecoration(
                              labelText: context.tr('Security Answer'),
                              prefixIcon: Icon(Icons.question_answer_outlined),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _password,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: context.tr('New Password'),
                              prefixIcon: Icon(Icons.lock_outline),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _confirm,
                            obscureText: true,
                            decoration: InputDecoration(
                              labelText: context.tr('Confirm New Password'),
                              prefixIcon: Icon(Icons.lock_outline),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: auth.isLoading
                                ? null
                                : () async {
                                    final success = await auth.recoverPassword(
                                      securityAnswer: _answer.text,
                                      newPassword: _password.text,
                                      confirmPassword: _confirm.text,
                                    );
                                    if (success && context.mounted) {
                                      Navigator.pop(context);
                                    }
                                  },
                            child: Text(context.tr('Reset Password')),
                          ),
                        ],
                        if (auth.isLoading) ...[
                          const SizedBox(height: 12),
                          const Center(child: CircularProgressIndicator()),
                        ],
                        if (auth.errorMessage != null)
                          _RecoveryMessage(auth.errorMessage!, colors.error),
                        if (auth.statusMessage != null)
                          _RecoveryMessage(
                            auth.statusMessage!,
                            colors.primary,
                          ),
                      ],
                    ),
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

class _RecoveryMessage extends StatelessWidget {
  const _RecoveryMessage(this.message, this.color);

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12),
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
