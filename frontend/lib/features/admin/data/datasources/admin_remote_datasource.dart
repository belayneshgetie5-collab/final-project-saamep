import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class AdminRemoteException implements Exception {
  const AdminRemoteException(this.code, this.message);

  final String code;
  final String message;

  @override
  String toString() => message;
}

class AdminRemoteDataSource {
  AdminRemoteDataSource({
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

  String? get currentUserId => _auth.currentUser?.uid;

  Future<Object?> get(
    String path, {
    Map<String, String> query = const {},
  }) async {
    final response = await _http
        .get(_endpoint(path, query), headers: await _headers())
        .timeout(const Duration(seconds: 20));
    return _decode(response);
  }

  Future<Object?> post(String path,
      [Map<String, Object?> body = const {}]) async {
    final response = await _http
        .post(
          _endpoint(path),
          headers: await _headers(json: true),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    return _decode(response);
  }

  Future<Object?> postMultipart(
    String path, {
    String method = 'POST',
    required Map<String, String> fields,
    required String fileName,
    required List<int> bytes,
  }) async {
    try {
      final request = http.MultipartRequest(method, _endpoint(path))
        ..headers.addAll(await _headers())
        ..fields.addAll(fields)
        ..files.add(http.MultipartFile.fromBytes(
          'file',
          bytes,
          filename: fileName,
        ));
      final streamed = await request.send().timeout(const Duration(minutes: 3));
      final response = await http.Response.fromStream(streamed)
          .timeout(const Duration(minutes: 3));
      return _decode(response);
    } on http.ClientException {
      throw AdminRemoteException(
        'backend_unreachable',
        'Cannot reach backend at $_apiBaseUrl. Start the backend and try again.',
      );
    } on TimeoutException {
      throw AdminRemoteException(
        'backend_timeout',
        'The upload to backend at $_apiBaseUrl timed out. Check the connection and try again.',
      );
    }
  }

  Future<Object?> put(String path, Map<String, Object?> body) async {
    final response = await _http
        .put(
          _endpoint(path),
          headers: await _headers(json: true),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    return _decode(response);
  }

  Future<Object?> patch(String path, Map<String, Object?> body) async {
    final response = await _http
        .patch(
          _endpoint(path),
          headers: await _headers(json: true),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    return _decode(response);
  }

  Future<void> delete(String path) async {
    final response = await _http
        .delete(_endpoint(path), headers: await _headers())
        .timeout(const Duration(seconds: 30));
    _decode(response);
  }

  Future<void> uploadSignedFile({
    required String signedUrl,
    required List<int> bytes,
    required String contentType,
  }) async {
    final response = await _http
        .put(
          Uri.parse(signedUrl),
          headers: {'content-type': contentType},
          body: bytes,
        )
        .timeout(const Duration(seconds: 60));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AdminRemoteException(
        'file_upload_failed',
        'The PDF upload failed (${response.statusCode}). Please retry.',
      );
    }
  }

  Future<List<int>> downloadFile(String url) async {
    final response =
        await _http.get(Uri.parse(url)).timeout(const Duration(seconds: 60));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw AdminRemoteException(
        'file_download_failed',
        'The learning file could not be downloaded (${response.statusCode}).',
      );
    }
    return response.bodyBytes;
  }

  Uri _endpoint(String path, [Map<String, String> query = const {}]) {
    if (_apiBaseUrl.isEmpty) {
      throw const AdminRemoteException(
        'service_unconfigured',
        'Admin API is not configured. Run the app in local demo mode or configure the API.',
      );
    }
    final apiPath = _apiBaseUrl.endsWith('/api') && path.startsWith('/api/')
        ? path.substring(4)
        : path;
    final uri = Uri.parse('$_apiBaseUrl$apiPath');
    final local = kDebugMode &&
        const {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host);
    if (uri.scheme != 'https' && !local) {
      throw const AdminRemoteException(
        'invalid_api_url',
        'Admin API must use HTTPS.',
      );
    }
    return uri.replace(queryParameters: query.isEmpty ? null : query);
  }

  Future<Map<String, String>> _headers({bool json = false}) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw const AdminRemoteException(
        'unauthenticated',
        'Sign in with an administrator account to continue.',
      );
    }
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw const AdminRemoteException(
        'invalid_token',
        'Your sign-in has expired. Sign in again.',
      );
    }
    return {
      'authorization': 'Bearer $token',
      'accept-language': _languageCode(),
      if (json) 'content-type': 'application/json',
    };
  }

  Object? _decode(http.Response response) {
    Object? decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        throw const AdminRemoteException(
          'invalid_response',
          'The admin service returned an unreadable response.',
        );
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded is Map<String, dynamic> ? decoded['error'] : null;
      final code = error is Map<String, dynamic>
          ? error['code']?.toString() ?? 'admin_request_failed'
          : 'admin_request_failed';
      final message = error is Map<String, dynamic>
          ? error['message']?.toString() ?? 'The admin request failed.'
          : 'The admin request failed (${response.statusCode}).';
      throw AdminRemoteException(code, message);
    }
    return decoded;
  }
}
