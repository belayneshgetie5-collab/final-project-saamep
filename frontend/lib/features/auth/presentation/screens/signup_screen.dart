import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../domain/entities/auth_user_entity.dart';
import '../../domain/entities/registration_entity.dart';
import '../providers/auth_provider.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final provider = context.read<AuthProvider>();
      if (provider.selectedRole != UserRole.student &&
          provider.selectedRole != UserRole.parent) {
        provider.setSelectedRole(UserRole.student);
      }
      if (provider.selectedRole == UserRole.student &&
          provider.value(AuthFormField.gradeSection).isEmpty) {
        provider.setFormValue(
          AuthFormField.gradeSection,
          AppConstants.defaultGrade,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Card(
                elevation: 3,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(28),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Consumer<AuthProvider>(
                    builder: (context, auth, _) => Column(
                      key: ValueKey(auth.formGeneration),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Icon(Icons.school_rounded,
                            size: 48, color: colors.primary),
                        const SizedBox(height: 8),
                        Text(
                          context.tr('SAAMEP'),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          context.tr(
                            'Smart Android Application for Ministry Exam Preparation',
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.tr('MAU Community School'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: colors.secondary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 20),
                        SegmentedButton<UserRole>(
                          segments: [
                            ButtonSegment(
                              value: UserRole.student,
                              label: Text(context.tr('Student')),
                              icon: Icon(Icons.school_outlined),
                            ),
                            ButtonSegment(
                              value: UserRole.parent,
                              label: Text(context.tr('Parent')),
                              icon: Icon(Icons.family_restroom),
                            ),
                          ],
                          selected: {
                            auth.selectedRole == UserRole.parent
                                ? UserRole.parent
                                : UserRole.student,
                          },
                          onSelectionChanged: (roles) {
                            final role = roles.first;
                            auth.setSelectedRole(role);
                            if (role == UserRole.student &&
                                auth
                                    .value(AuthFormField.gradeSection)
                                    .isEmpty) {
                              auth.setFormValue(
                                AuthFormField.gradeSection,
                                AppConstants.defaultGrade,
                              );
                            }
                          },
                        ),
                        const SizedBox(height: 8),
                        Text(
                          context.tr(
                            auth.selectedRole == UserRole.parent
                                ? 'Parent accounts require an exact student match and Admin approval.'
                                : 'Student accounts are Pending until approved by the System Administrator.',
                          ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                        const SizedBox(height: 18),
                        _SignupField(
                          field: AuthFormField.fullName,
                          label: auth.selectedRole == UserRole.parent
                              ? 'Parent Full Name'
                              : 'Full Name',
                          icon: Icons.badge_outlined,
                        ),
                        const SizedBox(height: 12),
                        const _SignupField(
                          field: AuthFormField.username,
                          label: 'Username',
                          icon: Icons.person_outline,
                          helper:
                              'One leading @ is removed; then use 3–32 letters/numbers with single . _ or - separators. Uniqueness is checked on submit.',
                        ),
                        const SizedBox(height: 12),
                        const _SignupField(
                          field: AuthFormField.email,
                          label: 'Email',
                          icon: Icons.alternate_email,
                        ),
                        if (auth.selectedRole == UserRole.student) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            key: ValueKey(
                              'signup-grade-${auth.value(AuthFormField.gradeSection)}',
                            ),
                            isExpanded: true,
                            initialValue:
                                auth.value(AuthFormField.gradeSection).isEmpty
                                    ? AppConstants.defaultGrade
                                    : auth.value(AuthFormField.gradeSection),
                            decoration: InputDecoration(
                              labelText: context.tr('Grade'),
                              prefixIcon: const Icon(Icons.class_outlined),
                              errorText: _translateError(
                                context,
                                auth.fieldError(AuthFormField.gradeSection),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'Grade 8',
                                child: Text(context.tr('Grade 8')),
                              ),
                              DropdownMenuItem(
                                value: 'Grade 8 / Section A',
                                child: Text(context.tr('Grade 8 / Section A')),
                              ),
                              DropdownMenuItem(
                                value: 'Grade 8 / Section B',
                                child: Text(context.tr('Grade 8 / Section B')),
                              ),
                              DropdownMenuItem(
                                value: 'Grade 8 / Section C',
                                child: Text(context.tr('Grade 8 / Section C')),
                              ),
                            ],
                            onChanged: (gradeSection) {
                              if (gradeSection != null) {
                                auth.setFormValue(
                                  AuthFormField.gradeSection,
                                  gradeSection,
                                );
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            isExpanded: true,
                            initialValue:
                                auth.value(AuthFormField.gender).isEmpty
                                    ? null
                                    : auth.value(AuthFormField.gender),
                            decoration: InputDecoration(
                              labelText: context.tr('Gender'),
                              prefixIcon: const Icon(Icons.person_outline),
                              errorText: _translateError(
                                context,
                                auth.fieldError(AuthFormField.gender),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            items: [
                              DropdownMenuItem(
                                  value: 'Female',
                                  child: Text(context.tr('Female'))),
                              DropdownMenuItem(
                                  value: 'Male',
                                  child: Text(context.tr('Male'))),
                              DropdownMenuItem(
                                  value: 'Other',
                                  child: Text(context.tr('Other'))),
                              DropdownMenuItem(
                                value: 'Prefer not to say',
                                child: Text(context.tr('Prefer not to say')),
                              ),
                            ],
                            onChanged: (gender) {
                              if (gender != null) {
                                auth.setFormValue(AuthFormField.gender, gender);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          const _SignupField(
                            field: AuthFormField.proofReference,
                            label: 'Student ID / Slip / Proof file name',
                            icon: Icons.verified_user_outlined,
                          ),
                          const SizedBox(height: 12),
                          const _SignupField(
                            field: AuthFormField.parentId,
                            label: 'Parent ID (optional)',
                            icon: Icons.family_restroom,
                          ),
                        ],
                        if (auth.selectedRole == UserRole.parent) ...[
                          const SizedBox(height: 12),
                          const _SignupField(
                            field: AuthFormField.linkedStudentUsername,
                            label: "Child's Student Username",
                            icon: Icons.link_rounded,
                            helper:
                                'Optional leading @ is removed before the exact school match.',
                          ),
                          const SizedBox(height: 12),
                          const _SignupField(
                            field: AuthFormField.parentId,
                            label: 'Parent ID',
                            icon: Icons.badge_outlined,
                          ),
                        ],
                        const SizedBox(height: 12),
                        InputDecorator(
                          decoration: InputDecoration(
                            labelText: context.tr('School'),
                            prefixIcon: Icon(Icons.account_balance_outlined),
                            border: OutlineInputBorder(),
                          ),
                          child: Text(context.tr(RegistrationEntity.school)),
                        ),
                        const SizedBox(height: 12),
                        _SignupField(
                          field: AuthFormField.password,
                          label: 'Password',
                          icon: Icons.lock_outline,
                          obscure: auth.obscurePassword,
                          suffix: IconButton(
                            tooltip: context.tr(
                              auth.obscurePassword
                                  ? 'Show password'
                                  : 'Hide password',
                            ),
                            onPressed: auth.togglePasswordVisibility,
                            icon: Icon(
                              auth.obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        _SignupField(
                          field: AuthFormField.confirmPassword,
                          label: 'Confirm Password',
                          icon: Icons.lock_outline,
                          obscure: auth.obscurePassword,
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          isExpanded: true,
                          initialValue:
                              auth.value(AuthFormField.securityQuestion).isEmpty
                                  ? null
                                  : auth.value(
                                      AuthFormField.securityQuestion,
                                    ),
                          decoration: InputDecoration(
                            labelText: context.tr('Security Question'),
                            prefixIcon: const Icon(Icons.help_outline),
                            errorText: _translateError(
                              context,
                              auth.fieldError(
                                AuthFormField.securityQuestion,
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          items: AuthProvider.securityQuestions
                              .map(
                                (question) => DropdownMenuItem(
                                  value: question,
                                  child: Text(
                                    context.tr(question),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (question) {
                            if (question != null) {
                              auth.setFormValue(
                                AuthFormField.securityQuestion,
                                question,
                              );
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        const _SignupField(
                          field: AuthFormField.securityAnswer,
                          label: 'Security Answer',
                          icon: Icons.question_answer_outlined,
                        ),
                        if (auth.errorMessage != null) ...[
                          const SizedBox(height: 14),
                          _FormMessage(auth.errorMessage!, colors.error),
                        ],
                        if (auth.statusMessage != null) ...[
                          const SizedBox(height: 14),
                          _FormMessage(auth.statusMessage!, colors.primary),
                        ],
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed: auth.isLoading ? null : auth.register,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(54),
                            shape: const StadiumBorder(),
                            textStyle: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          child: auth.isLoading
                              ? const SizedBox.square(
                                  dimension: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : Text(context.tr('Register / Sign Up')),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          alignment: WrapAlignment.center,
                          children: [
                            Text(context.tr('Already have an account? ')),
                            TextButton(
                              onPressed: () => Navigator.pop(context),
                              child: Text(context.tr('Login here')),
                            ),
                          ],
                        ),
                        Text(
                          context.tr(
                            'Teacher accounts are created by the System Administrator.',
                          ),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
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

class _SignupField extends StatelessWidget {
  const _SignupField({
    required this.field,
    required this.label,
    required this.icon,
    this.obscure = false,
    this.suffix,
    this.helper,
  });

  final AuthFormField field;
  final String label;
  final IconData icon;
  final bool obscure;
  final Widget? suffix;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    return TextField(
      obscureText: obscure,
      autocorrect: false,
      onChanged: (value) => auth.setFormValue(field, value),
      decoration: InputDecoration(
        labelText: context.tr(label),
        helperText: helper == null ? null : context.tr(helper!),
        errorText: _translateError(context, auth.fieldError(field)),
        prefixIcon: Icon(icon),
        suffixIcon: suffix,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}

class _FormMessage extends StatelessWidget {
  const _FormMessage(this.message, this.color);

  final String message;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
        liveRegion: true,
        child: Text(
          context.tr(message),
          textAlign: TextAlign.center,
          style: TextStyle(color: color, fontWeight: FontWeight.w700),
        ),
      );
}

String? _translateError(BuildContext context, String? error) =>
    error == null ? null : context.tr(error);
