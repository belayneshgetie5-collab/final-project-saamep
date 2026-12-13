import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/localization/app_localizations.dart';
import '../providers/auth_provider.dart';

class CredentialSetupScreen extends StatefulWidget {
  const CredentialSetupScreen({super.key});

  @override
  State<CredentialSetupScreen> createState() => _CredentialSetupScreenState();
}

class _CredentialSetupScreenState extends State<CredentialSetupScreen> {
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _answer = TextEditingController();
  String _question = AuthProvider.securityQuestions.first;

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    _answer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('Update account credentials')),
        actions: [
          TextButton.icon(
            onPressed: auth.isLoading
                ? null
                : () async {
                    await auth.logout();
                    if (context.mounted) {
                      Navigator.of(context)
                          .pushNamedAndRemoveUntil('/login', (_) => false);
                    }
                  },
            icon: const Icon(Icons.logout),
            label: Text(context.tr('Log out')),
          ),
        ],
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Icon(Icons.enhanced_encryption_outlined, size: 44),
                    const SizedBox(height: 12),
                    Text(
                      context.tr(
                        'Your administrator issued a temporary password. Set a permanent password and recovery question to continue.',
                      ),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 20),
                    TextField(
                      controller: _password,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: context.tr('New permanent password'),
                        helperText: context.tr('At least 12 characters.'),
                      ),
                    ),
                    TextField(
                      controller: _confirm,
                      obscureText: true,
                      decoration: InputDecoration(
                        labelText: context.tr('Confirm password'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: _question,
                      decoration: InputDecoration(
                        labelText: context.tr('Recovery question'),
                      ),
                      items: AuthProvider.securityQuestions
                          .map((question) => DropdownMenuItem(
                                value: question,
                                child: Text(context.tr(question)),
                              ))
                          .toList(),
                      onChanged: (value) {
                        if (value != null) setState(() => _question = value);
                      },
                    ),
                    TextField(
                      controller: _answer,
                      decoration: InputDecoration(
                        labelText: context.tr('Recovery answer'),
                      ),
                    ),
                    if (auth.errorMessage != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        context.tr(auth.errorMessage!),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: auth.isLoading ? null : _submit,
                      child: auth.isLoading
                          ? const CircularProgressIndicator()
                          : Text(context.tr('Save and continue')),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit() async {
    await context.read<AuthProvider>().completeCredentialSetup(
          newPassword: _password.text,
          confirmPassword: _confirm.text,
          securityQuestion: _question,
          securityAnswer: _answer.text,
        );
  }
}
