import 'package:flutter/foundation.dart';

import '../../../../core/constants/app_constants.dart';
import '../../domain/entities/auth_user_entity.dart';
import '../../domain/entities/registration_entity.dart';
import '../../domain/failures/auth_failures.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/get_current_user_usecase.dart';
import '../../domain/usecases/complete_credential_setup_usecase.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../domain/usecases/logout_usecase.dart';
import '../../domain/usecases/recover_password_usecase.dart';
import '../../domain/usecases/register_user_usecase.dart';
import '../../domain/value_objects/username_rules.dart';

enum AuthFormField {
  fullName,
  username,
  email,
  gradeSection,
  gender,
  proofReference,
  parentId,
  password,
  confirmPassword,
  securityQuestion,
  securityAnswer,
  linkedStudentUsername,
}

class AuthProvider extends ChangeNotifier {
  AuthProvider({
    required LoginUseCase loginUseCase,
    required RegisterUserUseCase registerUserUseCase,
    required RecoverPasswordUseCase recoverPasswordUseCase,
    required LogoutUseCase logoutUseCase,
    required GetCurrentUserUseCase getCurrentUserUseCase,
    this.completeCredentialSetupUseCase,
    this.authRepository,
    this.isDemoMode = false,
    this.onLogoutCleanup,
  })  : _loginUseCase = loginUseCase,
        _registerUserUseCase = registerUserUseCase,
        _recoverPasswordUseCase = recoverPasswordUseCase,
        _logoutUseCase = logoutUseCase,
        _getCurrentUserUseCase = getCurrentUserUseCase {
    if (isDemoMode) {
      _username = _demoCredentials[_selectedRole]!.$1;
      _password = _demoCredentials[_selectedRole]!.$2;
    }
  }

  static const securityQuestions = [
    'What was the name of your first school?',
    'What is the name of your favorite teacher?',
    'What city were you born in?',
  ];

  final LoginUseCase _loginUseCase;
  final RegisterUserUseCase _registerUserUseCase;
  final RecoverPasswordUseCase _recoverPasswordUseCase;
  final LogoutUseCase _logoutUseCase;
  final GetCurrentUserUseCase _getCurrentUserUseCase;
  final CompleteCredentialSetupUseCase? completeCredentialSetupUseCase;
  final AuthRepository? authRepository;
  final bool isDemoMode;
  final Future<void> Function(AuthUserEntity? user)? onLogoutCleanup;

  UserRole _selectedRole = UserRole.student;
  String _username = '';
  String _password = '';
  bool _obscurePassword = true;
  bool _isLoading = false;
  int _formGeneration = 0;
  AuthUserEntity? _user;
  String? _errorMessage;
  String? _statusMessage;
  String? _recoveryQuestion;
  final Map<AuthFormField, String> _values = {};
  final Map<AuthFormField, String> _fieldErrors = {};

  UserRole get selectedRole => _selectedRole;
  String get username => _username;
  String get password => _password;
  bool get obscurePassword => _obscurePassword;
  bool get isLoading => _isLoading;
  int get formGeneration => _formGeneration;
  AuthUserEntity? get user => _user;
  String? get errorMessage => _errorMessage;
  String? get statusMessage => _statusMessage;
  String? get recoveryQuestion => _recoveryQuestion;
  String value(AuthFormField field) => _values[field] ?? '';
  String? fieldError(AuthFormField field) => _fieldErrors[field];

  void setSelectedRole(UserRole role) {
    _selectedRole = role;
    if (isDemoMode) {
      final credentials = _demoCredentials[role]!;
      _username = credentials.$1;
      _password = credentials.$2;
    }
    _clearMessages();
    notifyListeners();
  }

  static const _demoCredentials = <UserRole, (String, String)>{
    UserRole.student: ('seble', 'password123'),
    UserRole.teacher: ('teacher_abay', 'password123'),
    UserRole.parent: ('parent_mengstu', 'password123'),
    UserRole.admin: ('admin_mau', 'password123'),
  };

  static (String, String) demoCredentialsFor(UserRole role) =>
      _demoCredentials[role]!;

  void setUsername(String value) {
    _username = value;
    _errorMessage = null;
    notifyListeners();
  }

  void setPassword(String value) {
    _password = value;
    _errorMessage = null;
    notifyListeners();
  }

  void togglePasswordVisibility() {
    _obscurePassword = !_obscurePassword;
    notifyListeners();
  }

  void setFormValue(AuthFormField field, String value) {
    _values[field] = value;
    _fieldErrors.remove(field);
    _errorMessage = null;
    _statusMessage = null;
    notifyListeners();
  }

  Future<bool> completeCredentialSetup({
    required String newPassword,
    required String confirmPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    if (newPassword.length < 12 ||
        newPassword != confirmPassword ||
        securityQuestion.trim().isEmpty ||
        securityAnswer.trim().length < 2) {
      _errorMessage =
          'Use a matching password of at least 12 characters and complete both recovery fields.';
      notifyListeners();
      return false;
    }
    final useCase = completeCredentialSetupUseCase;
    if (useCase == null) {
      _errorMessage = 'Credential setup is unavailable in this session.';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await useCase(
        newPassword: newPassword,
        securityQuestion: securityQuestion.trim(),
        securityAnswer: securityAnswer.trim(),
      );
      _statusMessage = 'Password and recovery question updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (error) {
      _errorMessage = 'Credential setup failed: $error';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateTeacherProfile({
    required String fullName,
    required String specialization,
  }) async {
    final repository = authRepository;
    if (_user?.role != UserRole.teacher ||
        repository == null ||
        fullName.trim().isEmpty ||
        fullName.trim().length > 120 ||
        !_teacherSubjects.contains(specialization)) {
      _errorMessage = 'Enter a valid name and teaching specialization.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await repository.updateTeacherProfile(
        fullName: fullName.trim(),
        specialization: specialization,
      );
      _statusMessage = 'Profile updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateStudentProfile({required String fullName}) async {
    final repository = authRepository;
    if (_user?.role != UserRole.student ||
        repository is! StudentProfileRepository ||
        fullName.trim().isEmpty ||
        fullName.trim().length > 120) {
      _errorMessage = 'Enter a valid student name.';
      notifyListeners();
      return false;
    }
    final studentRepository = repository as StudentProfileRepository;
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await studentRepository.updateStudentProfile(
        fullName: fullName.trim(),
      );
      _statusMessage = 'Profile updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (error) {
      _errorMessage = 'Profile update failed: $error';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateStudentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final repository = authRepository;
    if (_user?.role != UserRole.student ||
        repository is! StudentProfileRepository ||
        securityQuestion.trim().isEmpty ||
        securityQuestion.trim().length > 200 ||
        securityAnswer.trim().length < 2 ||
        securityAnswer.trim().length > 200) {
      _errorMessage = 'Enter a valid recovery question and answer.';
      notifyListeners();
      return false;
    }
    final studentRepository = repository as StudentProfileRepository;
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await studentRepository.updateStudentSecurityQuestion(
        securityQuestion: securityQuestion.trim(),
        securityAnswer: securityAnswer.trim(),
      );
      _statusMessage = 'Recovery question updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (error) {
      _errorMessage = 'Recovery question update failed: $error';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> changeStudentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final repository = authRepository;
    if (_user?.role != UserRole.student ||
        repository is! StudentProfileRepository ||
        currentPassword.isEmpty ||
        newPassword.length < 12 ||
        newPassword.length > 128) {
      _errorMessage =
          'Use your current password and a new password of at least 12 characters.';
      notifyListeners();
      return false;
    }
    final studentRepository = repository as StudentProfileRepository;
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await studentRepository.changeStudentPassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _statusMessage = 'Password updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } catch (error) {
      _errorMessage = 'Password update failed: $error';
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final repository = authRepository;
    if (_user?.role != UserRole.teacher ||
        repository == null ||
        securityQuestion.trim().isEmpty ||
        securityQuestion.trim().length > 200 ||
        securityAnswer.trim().length < 2 ||
        securityAnswer.trim().length > 200) {
      _errorMessage = 'Enter a valid recovery question and answer.';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await repository.updateTeacherSecurityQuestion(
        securityQuestion: securityQuestion.trim(),
        securityAnswer: securityAnswer.trim(),
      );
      _statusMessage = 'Recovery question updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final repository = authRepository;
    if (_user?.role != UserRole.teacher ||
        repository == null ||
        currentPassword.isEmpty ||
        newPassword.length < 12 ||
        newPassword.length > 128) {
      _errorMessage =
          'Use your current password and a new password of at least 12 characters.';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await repository.changeTeacherPassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _statusMessage = 'Password updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateParentProfile({
    required String fullName,
    required String relation,
  }) async {
    final repository = authRepository;
    if (_user?.role != UserRole.parent ||
        repository == null ||
        fullName.trim().isEmpty ||
        fullName.trim().length > 120 ||
        relation.trim().isEmpty ||
        relation.trim().length > 80) {
      _errorMessage = 'Enter a valid name and relation.';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await repository.updateParentProfile(
        fullName: fullName.trim(),
        relation: relation.trim(),
      );
      _statusMessage = 'Profile updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final repository = authRepository;
    if (_user?.role != UserRole.parent ||
        repository == null ||
        securityQuestion.trim().isEmpty ||
        securityQuestion.trim().length > 200 ||
        securityAnswer.trim().length < 2 ||
        securityAnswer.trim().length > 200) {
      _errorMessage = 'Enter a valid recovery question and answer.';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await repository.updateParentSecurityQuestion(
        securityQuestion: securityQuestion.trim(),
        securityAnswer: securityAnswer.trim(),
      );
      _statusMessage = 'Recovery question updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final repository = authRepository;
    if (_user?.role != UserRole.parent ||
        repository == null ||
        currentPassword.isEmpty ||
        newPassword.length < 12 ||
        newPassword.length > 128) {
      _errorMessage =
          'Use your current password and a new password of at least 12 characters.';
      notifyListeners();
      return false;
    }
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      _user = await repository.changeParentPassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      _statusMessage = 'Password updated.';
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  static const _teacherSubjects = [
    'Mathematics',
    'English',
    'General Science',
    'ሕብረተሰብ',
    'Citizenship',
    'አማርኛ',
  ];

  Future<AuthUserEntity?> login() async {
    if (_username.trim().isEmpty || _password.isEmpty) {
      _errorMessage = 'Enter your username or email and password.';
      notifyListeners();
      return null;
    }

    final identifier = _username.trim().contains('@')
        ? _username.trim().toLowerCase()
        : UsernameRules.normalize(_username);
    final isEmail = identifier.contains('@') &&
        RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(identifier);
    if (!isEmail && !UsernameRules.isValidCanonical(identifier)) {
      _errorMessage = 'Enter a valid username or email address.';
      notifyListeners();
      return null;
    }

    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      final authenticatedUser = await _loginUseCase(
        username: identifier,
        password: _password,
        selectedRole: _selectedRole,
      );
      _user = authenticatedUser;
      _username = '';
      _password = '';
      _statusMessage = isDemoMode
          ? 'Local demo session active. No real account was authenticated.'
          : 'Welcome to MAU Community School.';
      return _user;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  bool _validateRegistration() {
    _fieldErrors.clear();

    final fullName = value(AuthFormField.fullName).trim();
    if (fullName.isEmpty) {
      _fieldErrors[AuthFormField.fullName] = 'Full name is required.';
    } else if (fullName.length > 120) {
      _fieldErrors[AuthFormField.fullName] =
          'Full name must be 120 characters or fewer.';
    }

    final rawUsername = value(AuthFormField.username).trim();
    final username = UsernameRules.normalize(rawUsername);
    if (rawUsername.isEmpty) {
      _fieldErrors[AuthFormField.username] = 'Username is required.';
    } else if (!UsernameRules.isValidCanonical(username)) {
      _fieldErrors[AuthFormField.username] =
          username.length < UsernameRules.minLength ||
                  username.length > UsernameRules.maxLength
              ? 'Username must be 3–32 characters after removing one leading @.'
              : 'Use letters and numbers with single . _ or - separators.';
    }

    final email = value(AuthFormField.email).trim();
    if (email.isEmpty ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      _fieldErrors[AuthFormField.email] = 'Enter a valid email address.';
    }

    final password = value(AuthFormField.password);
    if (password.isEmpty) {
      _fieldErrors[AuthFormField.password] = 'Password is required.';
    } else if (password.length < 12 || password.length > 128) {
      _fieldErrors[AuthFormField.password] =
          'Password must be 12–128 characters.';
    }

    final confirmation = value(AuthFormField.confirmPassword);
    if (confirmation.isEmpty) {
      _fieldErrors[AuthFormField.confirmPassword] =
          'Password confirmation is required.';
    } else if (confirmation != password) {
      _fieldErrors[AuthFormField.confirmPassword] = 'Passwords do not match.';
    }

    final question = value(AuthFormField.securityQuestion).trim();
    if (question.isEmpty) {
      _fieldErrors[AuthFormField.securityQuestion] =
          'Security question is required.';
    } else if (!securityQuestions.contains(question)) {
      _fieldErrors[AuthFormField.securityQuestion] =
          'Choose a security question from the list.';
    } else if (question.length > 200) {
      _fieldErrors[AuthFormField.securityQuestion] =
          'Security question must be 200 characters or fewer.';
    }

    final answer = value(AuthFormField.securityAnswer).trim();
    if (answer.isEmpty) {
      _fieldErrors[AuthFormField.securityAnswer] =
          'Security answer is required.';
    } else if (answer.length < 2) {
      _fieldErrors[AuthFormField.securityAnswer] =
          'Security answer must contain at least 2 characters.';
    } else if (answer.length > 200) {
      _fieldErrors[AuthFormField.securityAnswer] =
          'Security answer must be 200 characters or fewer.';
    }

    if (_selectedRole == UserRole.student) {
      if (!{'Female', 'Male', 'Other', 'Prefer not to say'}
          .contains(value(AuthFormField.gender))) {
        _fieldErrors[AuthFormField.gender] = 'Choose a gender option.';
      }
      final proofReference = value(AuthFormField.proofReference).trim();
      if (proofReference.isEmpty || proofReference.length > 255) {
        _fieldErrors[AuthFormField.proofReference] =
            'Enter an ID, slip reference, or proof file name.';
      }
      final gradeSection = value(AuthFormField.gradeSection).trim();
      if (gradeSection.isEmpty) {
        _fieldErrors[AuthFormField.gradeSection] =
            'Grade / Section is required.';
      } else if (!AppConstants.isGradeSection(gradeSection)) {
        _fieldErrors[AuthFormField.gradeSection] =
            'Choose Grade 8, with an optional section.';
      } else if (gradeSection.length > 80) {
        _fieldErrors[AuthFormField.gradeSection] =
            'Grade / Section must be 80 characters or fewer.';
      }
    } else if (_selectedRole == UserRole.parent) {
      final parentId = value(AuthFormField.parentId).trim();
      if (parentId.length > 80) {
        _fieldErrors[AuthFormField.parentId] =
            'Parent ID must be 80 characters or fewer.';
      }
      final rawStudentUsername =
          value(AuthFormField.linkedStudentUsername).trim();
      final studentUsername = UsernameRules.normalize(rawStudentUsername);
      if (rawStudentUsername.isEmpty) {
        _fieldErrors[AuthFormField.linkedStudentUsername] =
            "Child's student username is required.";
      } else if (!UsernameRules.isValidCanonical(studentUsername)) {
        _fieldErrors[AuthFormField.linkedStudentUsername] =
            studentUsername.length < UsernameRules.minLength ||
                    studentUsername.length > UsernameRules.maxLength
                ? 'Student username must be 3–32 characters.'
                : 'Use single . _ or - separators between letters and numbers.';
      }
    }

    notifyListeners();
    return _fieldErrors.isEmpty;
  }

  Future<RegistrationReceiptEntity?> register() async {
    if (_selectedRole != UserRole.student && _selectedRole != UserRole.parent) {
      _errorMessage = 'Teacher and Admin accounts are managed by the school.';
      notifyListeners();
      return null;
    }
    if (!_validateRegistration()) return null;

    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      final receipt = await _registerUserUseCase(
        RegistrationEntity(
          role: _selectedRole == UserRole.student
              ? RegistrationRole.student
              : RegistrationRole.parent,
          fullName: value(AuthFormField.fullName).trim(),
          username: UsernameRules.normalize(value(AuthFormField.username)),
          email: value(AuthFormField.email).trim().toLowerCase(),
          password: value(AuthFormField.password),
          securityQuestion: value(AuthFormField.securityQuestion),
          securityAnswer: value(AuthFormField.securityAnswer).trim(),
          gradeSection: _selectedRole == UserRole.student
              ? value(AuthFormField.gradeSection).trim()
              : null,
          linkedStudentUsername: _selectedRole == UserRole.parent
              ? UsernameRules.normalize(
                  value(AuthFormField.linkedStudentUsername),
                )
              : null,
          gender: _selectedRole == UserRole.student
              ? value(AuthFormField.gender)
              : null,
          proofReference: _selectedRole == UserRole.student
              ? value(AuthFormField.proofReference).trim()
              : null,
          parentId: value(AuthFormField.parentId).trim().isEmpty
              ? null
              : value(AuthFormField.parentId).trim(),
        ),
      );
      _statusMessage = receipt.status.toLowerCase() == 'active'
          ? 'Registration complete. Your account is active for MAU Community School.'
          : 'Registration submitted — Account Pending Admin Approval '
              'for MAU Community School.';
      _eraseRegistrationSecrets();
      return receipt;
    } on RegistrationQueuedFailure catch (failure) {
      _statusMessage = failure.message;
      _eraseRegistrationSecrets();
      return null;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return null;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadRecoveryQuestion(String username) async {
    if (username.trim().isEmpty) {
      _errorMessage = 'Enter your username first.';
      notifyListeners();
      return;
    }
    _recoveryQuestion = null;
    _username = username.trim();
    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      final recovery = await _recoverPasswordUseCase.getQuestion(username);
      _recoveryQuestion = recovery.question;
      _username = recovery.username;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> recoverPassword({
    required String securityAnswer,
    required String newPassword,
    required String confirmPassword,
  }) async {
    if (_username.trim().isEmpty || _recoveryQuestion == null) {
      _errorMessage = 'Request your registered security question first.';
      notifyListeners();
      return false;
    }
    if (securityAnswer.trim().isEmpty ||
        newPassword.length < 12 ||
        newPassword != confirmPassword) {
      _errorMessage = newPassword != confirmPassword
          ? 'Passwords do not match.'
          : 'Enter a security answer and a password of at least 12 characters.';
      notifyListeners();
      return false;
    }

    _isLoading = true;
    _clearMessages();
    notifyListeners();
    try {
      await _recoverPasswordUseCase(
        username: _username,
        securityAnswer: securityAnswer.trim(),
        newPassword: newPassword,
      );
      _statusMessage = 'Password updated. You can now sign in.';
      _recoveryQuestion = null;
      return true;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<AuthUserEntity?> restoreSession() async {
    try {
      _user = await _getCurrentUserUseCase();
      return _user;
    } on AuthFailure catch (failure) {
      _errorMessage = failure.message;
      notifyListeners();
      return null;
    }
  }

  void onQueuedRegistrationsSynced(int count) {
    if (count <= 0) return;
    _statusMessage =
        '$count registration(s) submitted — Account Pending Admin Approval '
        'for MAU Community School.';
    notifyListeners();
  }

  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();
    try {
      await _logoutUseCase();
    } finally {
      try {
        await onLogoutCleanup?.call(_user);
      } finally {
        _user = null;
        if (isDemoMode) {
          final credentials = _demoCredentials[_selectedRole]!;
          _username = credentials.$1;
          _password = credentials.$2;
        } else {
          _username = '';
          _password = '';
        }
        _values.clear();
        _fieldErrors.clear();
        _clearMessages();
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  void _clearMessages() {
    _errorMessage = null;
    _statusMessage = null;
  }

  void _eraseRegistrationSecrets() {
    _values.remove(AuthFormField.password);
    _values.remove(AuthFormField.confirmPassword);
    _values.remove(AuthFormField.securityAnswer);
    _formGeneration++;
  }
}
