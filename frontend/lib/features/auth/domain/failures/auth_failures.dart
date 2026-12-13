sealed class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

class InvalidCredentialsFailure extends AuthFailure {
  const InvalidCredentialsFailure() : super('Invalid username or password.');
}

class PendingApprovalFailure extends AuthFailure {
  const PendingApprovalFailure()
      : super('Your account is pending Admin approval.');
}

class AccountSuspendedFailure extends AuthFailure {
  const AccountSuspendedFailure()
      : super('Your account has been suspended. Contact the school administrator.');
}

class RoleMismatchFailure extends AuthFailure {
  const RoleMismatchFailure()
      : super('This account does not match the selected sign-in role.');
}

class UsernameTakenFailure extends AuthFailure {
  const UsernameTakenFailure() : super('That username is already in use.');
}

class ParentLinkFailure extends AuthFailure {
  const ParentLinkFailure() : super('Student Username not found');
}

class InvalidRecoveryAnswerFailure extends AuthFailure {
  const InvalidRecoveryAnswerFailure()
      : super('The security answer did not match.');
}

class NetworkFailure extends AuthFailure {
  const NetworkFailure()
      : super('Network unavailable. Check your connection and try again.');
}

class RegistrationQueuedFailure extends AuthFailure {
  const RegistrationQueuedFailure()
      : super(
          'Registration saved securely on this device. It will sync once the '
          'SAAMEP registration service is configured and reachable; login is '
          'not enabled yet.',
        );
}

class LocalStorageFailure extends AuthFailure {
  const LocalStorageFailure()
      : super('Could not safely access the local session store.');
}

class AuthServiceFailure extends AuthFailure {
  const AuthServiceFailure()
      : super('The authentication service could not process the request.');
}

class FirebaseSetupRequiredFailure extends AuthFailure {
  const FirebaseSetupRequiredFailure()
      : super(
          'Online sign-in requires Firebase Web configuration and the SAAMEP API.',
        );
}
