import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../../../core/constants/app_constants.dart';
import '../../domain/failures/auth_failures.dart';
import '../../../../core/network/socket_exception_stub.dart'
    if (dart.library.io) 'dart:io' show SocketException;
import '../../domain/entities/auth_user_entity.dart';
import '../models/auth_user_model.dart';
import '../models/registration_model.dart';

class AuthRemoteException implements Exception {
  const AuthRemoteException(this.code);

  final String code;
}

abstract interface class PreferredLanguageRemoteDataSource {
  Future<void> updatePreferredLanguage(String languageCode);
}

abstract interface class AuthRemoteDataSource {
  Future<AuthUserModel> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  });

  Future<RegistrationReceiptModel> register(RegistrationModel request);

  Future<String> getRecoveryQuestion(String username);

  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  });

  Future<AuthUserModel> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  });

  Future<AuthUserModel> updateTeacherProfile({
    required String fullName,
    required String specialization,
  });

  Future<AuthUserModel> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  });

  Future<AuthUserModel> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<AuthUserModel> updateParentProfile({
    required String fullName,
    required String relation,
  });

  Future<AuthUserModel> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  });

  Future<AuthUserModel> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<AuthUserModel?> currentProfile();

  Future<void> logout();
}

abstract interface class StudentProfileRemoteDataSource {
  Future<AuthUserModel> updateStudentProfile({required String fullName});
  Future<AuthUserModel> updateStudentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  });
}

class FirebaseAuthRemoteDataSource
    implements
        AuthRemoteDataSource,
        StudentProfileRemoteDataSource,
        PreferredLanguageRemoteDataSource {
  FirebaseAuthRemoteDataSource({
    required FirebaseAuth firebaseAuth,
    required http.Client httpClient,
    required String apiBaseUrl,
    String Function()? languageCode,
  })  : _auth = firebaseAuth,
        _http = httpClient,
        _apiBaseUrl = apiBaseUrl.replaceFirst(RegExp(r'/+$'), ''),
        _languageCode = languageCode ?? _english;

  final FirebaseAuth _auth;
  final http.Client _http;
  final String _apiBaseUrl;
  final String Function() _languageCode;

  static String _english() => 'en';

  Map<String, String> _headers({
    String? token,
    bool json = false,
    String? idempotencyKey,
  }) => {
        'accept-language': _languageCode(),
        if (token != null) 'authorization': 'Bearer $token',
        if (json) 'content-type': 'application/json',
        if (idempotencyKey != null) 'idempotency-key': idempotencyKey,
      };

  Uri _endpoint(String path) {
    if (_apiBaseUrl.isEmpty) {
      throw const AuthRemoteException('service_unconfigured');
    }
    final uri = Uri.parse('$_apiBaseUrl$path');
    final isLocalDevelopment = kDebugMode &&
        const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host);
    if (uri.scheme != 'https' && !isLocalDevelopment) {
      throw const AuthServiceFailure();
    }
    return uri;
  }

  @override
  Future<AuthUserModel> login({
    required String username,
    required String password,
    required UserRole selectedRole,
  }) async {
    final gateResponse = await _http
        .post(
          _endpoint('/auth/login/attempt'),
          headers: _headers(json: true),
          body: jsonEncode({'identifier': username.trim()}),
        )
        .timeout(const Duration(seconds: 15));
    final gateData = _decodeResponse(gateResponse);
    final firebaseEmail = gateData['firebaseEmail'];
    if (firebaseEmail is! String ||
        !firebaseEmail.endsWith('@auth.saamep.invalid')) {
      throw const AuthServiceFailure();
    }

    final credential = await _auth.signInWithEmailAndPassword(
      email: firebaseEmail,
      password: password,
    );
    final firebaseUser = credential.user;
    if (firebaseUser == null) {
      throw const AuthServiceFailure();
    }

    try {
      final token = await firebaseUser.getIdToken();
      if (token == null) throw const AuthServiceFailure();
      final response = await _http.get(
        _endpoint('/auth/profile'),
        headers: _headers(token: token),
      ).timeout(const Duration(seconds: 15));
      final data = _decodeResponse(response);
      final profile = AuthUserModel.fromJson(data);

      if (profile.status == AccountStatus.pending) {
        throw const PendingApprovalFailure();
      }
      if (profile.status == AccountStatus.suspended) {
        throw const AccountSuspendedFailure();
      }
      if (profile.role != selectedRole) {
        throw const RoleMismatchFailure();
      }

      return profile;
    } on PendingApprovalFailure {
      await _auth.signOut();
      rethrow;
    } on AccountSuspendedFailure {
      await _auth.signOut();
      rethrow;
    } on RoleMismatchFailure {
      await _auth.signOut();
      rethrow;
    } on AuthServiceFailure {
      await _auth.signOut();
      rethrow;
    } on AuthFailure {
      await _auth.signOut();
      rethrow;
    } on AuthRemoteException {
      await _auth.signOut();
      rethrow;
    } on FirebaseException {
      await _auth.signOut();
      rethrow;
    } on http.ClientException {
      await _auth.signOut();
      rethrow;
    } on SocketException {
      await _auth.signOut();
      rethrow;
    } on TimeoutException {
      await _auth.signOut();
      rethrow;
    } on FormatException {
      await _auth.signOut();
      rethrow;
    }
  }

  @override
  Future<RegistrationReceiptModel> register(
    RegistrationModel request,
  ) async {
    final response = await _http
        .post(
          _endpoint('/auth/register'),
          headers: _headers(json: true, idempotencyKey: request.requestId),
          body: jsonEncode(request.toJson()),
        )
        .timeout(const Duration(seconds: 20));
    final data = _decodeResponse(response);
    final receipt = RegistrationReceiptModel.fromJson(data);
    if (!const {'pending', 'active'}.contains(receipt.status.toLowerCase()) ||
        receipt.school != AppConstants.schoolName) {
      throw const AuthServiceFailure();
    }
    return receipt;
  }

  @override
  Future<String> getRecoveryQuestion(String username) async {
    final response = await _http
        .get(
          _endpoint('/auth/recovery-question')
              .replace(queryParameters: {'username': username.trim()}),
          headers: _headers(),
        )
        .timeout(const Duration(seconds: 15));
    final data = _decodeResponse(response);
    final question = data['question'];
    if (question is! String || question.isEmpty) {
      throw const AuthServiceFailure();
    }
    return question;
  }

  @override
  Future<void> recoverPassword({
    required String username,
    required String securityAnswer,
    required String newPassword,
  }) async {
    final response = await _http
        .post(
          _endpoint('/auth/recover'),
          headers: _headers(json: true),
          body: jsonEncode({
            'username': username.trim(),
            'securityAnswer': securityAnswer.trim(),
            'newPassword': newPassword,
          }),
        )
        .timeout(const Duration(seconds: 20));
    _decodeResponse(response);
  }

  @override
  Future<AuthUserModel> completeCredentialSetup({
    required String newPassword,
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) throw const AuthServiceFailure();
    final token = await firebaseUser.getIdToken();
    if (token == null) throw const AuthServiceFailure();
    final response = await _http
        .post(
          _endpoint('/auth/complete-credential-setup'),
          headers: _headers(token: token, json: true),
          body: jsonEncode({
            'newPassword': newPassword,
            'securityQuestion': securityQuestion,
            'securityAnswer': securityAnswer,
          }),
        )
        .timeout(const Duration(seconds: 20));
    return AuthUserModel.fromJson(_decodeResponse(response));
  }

  @override
  Future<AuthUserModel> updateTeacherProfile({
    required String fullName,
    required String specialization,
  }) async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) throw const AuthServiceFailure();
    final token = await firebaseUser.getIdToken();
    if (token == null) throw const AuthServiceFailure();
    final response = await _http
        .put(
          _endpoint('/auth/teacher/profile'),
          headers: _headers(token: token, json: true),
          body: jsonEncode({
            'fullName': fullName.trim(),
            'specialization': specialization,
          }),
        )
        .timeout(const Duration(seconds: 20));
    return AuthUserModel.fromJson(_decodeResponse(response));
  }

  @override
  Future<AuthUserModel> updateTeacherSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) throw const AuthServiceFailure();
    final token = await firebaseUser.getIdToken();
    if (token == null) throw const AuthServiceFailure();
    final response = await _http
        .put(
          _endpoint('/auth/teacher/security-question'),
          headers: _headers(token: token, json: true),
          body: jsonEncode({
            'securityQuestion': securityQuestion.trim(),
            'securityAnswer': securityAnswer.trim(),
          }),
        )
        .timeout(const Duration(seconds: 20));
    return AuthUserModel.fromJson(_decodeResponse(response));
  }

  @override
  Future<AuthUserModel> changeTeacherPassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final firebaseUser = _auth.currentUser;
    final email = firebaseUser?.email;
    if (firebaseUser == null || email == null) {
      throw const AuthServiceFailure();
    }
    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await firebaseUser.reauthenticateWithCredential(credential);
    await firebaseUser.updatePassword(newPassword);
    final updatedProfile = await currentProfile();
    if (updatedProfile == null) throw const AuthServiceFailure();
    return updatedProfile;
  }

  @override
  Future<AuthUserModel> updateParentProfile({
    required String fullName,
    required String relation,
  }) async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) throw const AuthServiceFailure();
    final token = await firebaseUser.getIdToken();
    if (token == null) throw const AuthServiceFailure();
    final response = await _http
        .put(
          _endpoint('/auth/parent/profile'),
          headers: _headers(token: token, json: true),
          body: jsonEncode(
              {'fullName': fullName.trim(), 'relation': relation.trim()}),
        )
        .timeout(const Duration(seconds: 20));
    return AuthUserModel.fromJson(_decodeResponse(response));
  }

  @override
  Future<AuthUserModel> updateParentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) throw const AuthServiceFailure();
    final token = await firebaseUser.getIdToken();
    if (token == null) throw const AuthServiceFailure();
    final response = await _http
        .put(
          _endpoint('/auth/parent/security-question'),
          headers: _headers(token: token, json: true),
          body: jsonEncode({
            'securityQuestion': securityQuestion.trim(),
            'securityAnswer': securityAnswer.trim(),
          }),
        )
        .timeout(const Duration(seconds: 20));
    return AuthUserModel.fromJson(_decodeResponse(response));
  }

  @override
  Future<AuthUserModel> changeParentPassword({
    required String currentPassword,
    required String newPassword,
  }) =>
      changeTeacherPassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );

  @override
  Future<AuthUserModel> updateStudentProfile({
    required String fullName,
  }) async {
    final token = await _requireIdToken();
    final response = await _http
        .put(
          _endpoint('/student/profile'),
          headers: _headers(token: token, json: true),
          body: jsonEncode({'fullName': fullName.trim()}),
        )
        .timeout(const Duration(seconds: 20));
    return AuthUserModel.fromJson(_decodeResponse(response));
  }

  @override
  Future<AuthUserModel> updateStudentSecurityQuestion({
    required String securityQuestion,
    required String securityAnswer,
  }) async {
    final token = await _requireIdToken();
    final response = await _http
        .put(
          _endpoint('/student/security-question'),
          headers: _headers(token: token, json: true),
          body: jsonEncode({
            'securityQuestion': securityQuestion.trim(),
            'securityAnswer': securityAnswer.trim(),
          }),
        )
        .timeout(const Duration(seconds: 20));
    return AuthUserModel.fromJson(_decodeResponse(response));
  }

  Future<String> _requireIdToken() async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) throw const AuthServiceFailure();
    final token = await firebaseUser.getIdToken();
    if (token == null) throw const AuthServiceFailure();
    return token;
  }

  @override
  Future<AuthUserModel?> currentProfile() async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) return null;
    try {
      final token = await firebaseUser.getIdToken();
      if (token == null) return null;
      final response = await _http.get(
        _endpoint('/auth/profile'),
        headers: _headers(token: token),
      ).timeout(const Duration(seconds: 15));
      if (response.statusCode == 401 || response.statusCode == 404) {
        await _auth.signOut();
        return null;
      }

      final data = _decodeResponse(response);
      final profile = AuthUserModel.fromJson(data);
      if (profile.status != AccountStatus.active) {
        await _auth.signOut();
        return null;
      }
      return profile;
    } on PendingApprovalFailure {
      await _auth.signOut();
      return null;
    } on AccountSuspendedFailure {
      await _auth.signOut();
      return null;
    }
  }

  @override
  Future<void> logout() async {
    await _auth.signOut();
  }

  @override
  Future<void> updatePreferredLanguage(String languageCode) async {
    if (languageCode != 'en' && languageCode != 'am') {
      throw ArgumentError.value(languageCode, 'languageCode');
    }
    final token = await _requireIdToken();
    final response = await _http.patch(
      _endpoint('/auth/profile/language'),
      headers: _headers(token: token, json: true),
      body: jsonEncode({'preferredLanguage': languageCode}),
    ).timeout(const Duration(seconds: 20));
    _decodeResponse(response);
  }

  Map<String, dynamic> _decodeResponse(http.Response response) {
    final decoded =
        response.body.isEmpty ? <String, dynamic>{} : jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Invalid authentication response.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      if (response.statusCode == 429 || response.statusCode >= 500) {
        throw const NetworkFailure();
      }
      final errorPayload = decoded['error'];
      final code = (errorPayload is Map<String, dynamic>
                  ? errorPayload['code']?.toString()
                  : decoded['code']?.toString())
              ?.toLowerCase() ??
          'service_error';
      switch (code) {
        case 'invalid_credentials':
          throw const InvalidCredentialsFailure();
        case 'pending_approval':
          throw const PendingApprovalFailure();
        case 'account_suspended':
        case 'account_blocked':
          throw const AccountSuspendedFailure();
        case 'username_taken':
          throw const UsernameTakenFailure();
        case 'student_link_not_found':
        case 'parent_link_invalid':
        case 'invalid_student_link':
          throw const ParentLinkFailure();
        case 'invalid_security_answer':
        case 'recovery_failed':
          throw const InvalidRecoveryAnswerFailure();
        case 'network_error':
          throw const NetworkFailure();
        default:
          throw AuthRemoteException(code);
      }
    }
    return decoded;
  }
}
