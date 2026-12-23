import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

const _apiBaseUrlOverride = String.fromEnvironment('API_BASE_URL');
final apiBaseUrl = _apiBaseUrlOverride.isNotEmpty
    ? _apiBaseUrlOverride
    : kIsWeb
        ? 'http://localhost:8080'
        : 'https://findmystay-api.onrender.com';

class MobileApiException implements Exception {
  final int statusCode;
  final String message;

  const MobileApiException(this.statusCode, this.message);

  @override
  String toString() => message;
}

class ApiDocument {
  final String id;
  final bool exists;
  final Map<String, dynamic> _values;

  ApiDocument.fromJson(Map<String, dynamic> json)
      : id = json['id']?.toString() ?? '',
        exists = json['exists'] != false,
        _values = Map<String, dynamic>.from(json)
          ..remove('id')
          ..remove('exists');

  dynamic operator [](String key) => _values[key];
  Map<String, dynamic> data() => Map<String, dynamic>.from(_values);
}

class ApiQuerySnapshot {
  final List<ApiDocument> docs;
  const ApiQuerySnapshot(this.docs);

  int get size => docs.length;
  bool get isEmpty => docs.isEmpty;
}

class MobileApi {
  static final http.Client _client = http.Client();
  static final Uri _base = Uri.parse(apiBaseUrl);

  static Future<String> idToken() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw StateError('Sign in before contacting the API.');
    final token = await user.getIdToken();
    if (token == null || token.isEmpty) {
      throw StateError('Firebase did not provide an authentication token.');
    }
    return token;
  }

  static Future<dynamic> get(String path, {Map<String, String>? query}) =>
      request('GET', path, query: query);

  static Future<dynamic> post(String path, [Map<String, dynamic>? body]) =>
      request('POST', path, body: body);

  static Future<dynamic> put(String path, [Map<String, dynamic>? body]) =>
      request('PUT', path, body: body);

  static Future<dynamic> patch(String path, [Map<String, dynamic>? body]) =>
      request('PATCH', path, body: body);

  static Future<dynamic> delete(String path) => request('DELETE', path);

  /// POST that needs no signed-in user (used for phone OTP).
  static Future<Map<String, dynamic>> public(
      String path, Map<String, dynamic> body) async {
    final uri = _base.replace(
        path: '${_base.path.replaceFirst(RegExp(r'/$'), '')}$path');
    final response = await _client
        .post(uri,
            headers: {'Content-Type': 'application/json'}, body: jsonEncode(body))
        .timeout(const Duration(seconds: 65));
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const MobileApiException(502, 'Server is not ready. Try again shortly.');
    }
    if (response.statusCode >= 300) {
      throw MobileApiException(response.statusCode,
          '${(decoded is Map ? decoded['error'] : null) ?? 'Request failed.'}');
    }
    return map(decoded);
  }

  static Future<dynamic> request(
    String method,
    String path, {
    Map<String, String>? query,
    Map<String, dynamic>? body,
  }) async {
    final uri = _base.replace(
      path: '${_base.path.replaceFirst(RegExp(r'/$'), '')}/app$path',
      queryParameters: query,
    );
    final request = http.Request(method, uri)
      ..headers['Accept'] = 'application/json'
      ..headers['Authorization'] = 'Bearer ${await idToken()}';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final streamed =
        await _client.send(request).timeout(const Duration(seconds: 65));
    final response = await http.Response.fromStream(streamed);
    dynamic decoded;
    if (response.body.isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        throw const MobileApiException(
            502, 'The backend returned an invalid response.');
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message =
          decoded is Map<String, dynamic> && decoded['error'] is String
              ? decoded['error'] as String
              : 'Backend request failed (${response.statusCode}).';
      throw MobileApiException(response.statusCode, message);
    }
    return decoded;
  }

  static Map<String, dynamic> map(dynamic value) {
    if (value is! Map) {
      throw const MobileApiException(
          502, 'Backend returned an unexpected response.');
    }
    return Map<String, dynamic>.from(value);
  }

  static List<dynamic> list(dynamic value) {
    if (value is! List) {
      throw const MobileApiException(
          502, 'Backend returned an unexpected response.');
    }
    return value;
  }

  static ApiDocument? document(dynamic value) =>
      value == null ? null : ApiDocument.fromJson(map(value));

  static ApiQuerySnapshot querySnapshot(dynamic value) => ApiQuerySnapshot(
        list(value).map((item) => ApiDocument.fromJson(map(item))).toList(),
      );
}
