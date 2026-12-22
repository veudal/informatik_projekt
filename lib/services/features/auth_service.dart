import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:informatik_projekt/services/api_service_base.dart';
import 'package:informatik_projekt/services/exceptions/session_expired_exception.dart';

import '../../config/app_config.dart';
import '../session_cache.dart';

mixin AuthService on ApiServiceBase {
  Future<void> renewToken() async {
    try {
      final response = await post('/auth/renew');
      await getStorage().write(
        key: AppConfig.storageTokenKey,
        value: jsonMap(response)['token'] as String,
      );
    } on SessionExpiredException {
      rethrow; // token rejected
    } catch (_) {
      // offline or server unavailable: keep the current token
    }
  }

  Future<bool> restoreSession() async {
    if (!await isAuthenticated()) return false;
    try {
      await renewToken();
      return true;
    } on SessionExpiredException {
      return false;
    }
  }

  Future<bool> isAuthenticated() async {
    final token = await getStorage().read(key: AppConfig.storageTokenKey);
    return token != null && token.isNotEmpty;
  }

  Future<void> logout() async {
    SessionCache.clear();
    await getStorage().delete(key: AppConfig.storageTokenKey);
  }

  Future<bool> login(String email, String password) async {
    final response = await http.post(
      Uri.parse('${ApiServiceBase.baseUrl}/auth/login'),
      headers: ApiServiceBase.jsonHeader,
      body: jsonEncode({'email': email, 'password': password}),
    );
    if (response.statusCode != HttpStatus.ok) return false;

    final body = jsonDecode(response.body);
    if (body is! Map<String, dynamic> ||
        body['token'] is! String ||
        (body['token'] as String).isEmpty) {
      throw const FormatException('Login response does not contain a token');
    }

    await getStorage().write(
      key: AppConfig.storageTokenKey,
      value: body['token'] as String,
    );
    return true;
  }

  Future<bool> isEmailRegistered(String email) async {
    final response = await http.get(
      Uri.parse(
        '${ApiServiceBase.baseUrl}/auth/check-email?email=${Uri.encodeQueryComponent(email)}',
      ),
      headers: ApiServiceBase.jsonHeader,
    );
    return response.statusCode == HttpStatus.ok;
  }

  Future<Map<String, dynamic>> register(
    String email,
    String password,
    String firstName,
    String lastName,
    String displayName,
    DateTime birthDate,
  ) async {
    final response = await http.post(
      Uri.parse('${ApiServiceBase.baseUrl}/auth/register'),
      headers: ApiServiceBase.jsonHeader,
      body: jsonEncode({
        'email': email,
        'password': password,
        'firstName': firstName,
        'lastName': lastName,
        'displayName': displayName,
        'birthDate': birthDate.toIso8601String(),
        'role': 'admin',
      }),
    );

    return {
      'success': ApiServiceBase.okOrCreated.contains(response.statusCode),
      'statusCode': response.statusCode,
      'body': response.body,
    };
  }

  Future<http.Response> authGet(String path) async {
    return buildAuthHeaders().then((headers) {
      return http.get(
        Uri.parse('${ApiServiceBase.baseUrl}$path'),
        headers: headers,
      );
    });
  }

  Future<Map<String, dynamic>> getMe() async => jsonMap(
    await get('/users/me', error: 'Fehler beim Laden des Profils'),
  );
}
