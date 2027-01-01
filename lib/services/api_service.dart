import 'dart:async';
import 'dart:convert';
import 'dart:core';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:informatik_projekt/config/app_config.dart';
import 'package:informatik_projekt/models/task.dart';
import 'package:informatik_projekt/services/api_service_base.dart';
import 'package:informatik_projekt/services/exceptions/api_exception.dart';
import 'package:informatik_projekt/services/exceptions/session_expired_exception.dart';
import 'package:informatik_projekt/services/features/auth_service.dart';
import 'package:informatik_projekt/services/features/calender_service.dart';
import 'package:informatik_projekt/services/features/family_service.dart';
import 'package:informatik_projekt/services/features/goal_service.dart';
import 'package:informatik_projekt/services/features/inivtation_service.dart';
import 'package:informatik_projekt/services/features/notification_service.dart';
import 'package:informatik_projekt/services/features/shopping_list_service.dart';
import 'package:informatik_projekt/services/features/transfer_service.dart';

part 'task_api.dart';

class ApiService extends ApiServiceBase
    with
        AuthService,
        CalenderService,
        FamilyService,
        GoalService,
        InivtationService,
        NotificationService,
        ShoppingListService,
        TransferService {
  final _storage = const FlutterSecureStorage();

  @override
  Future<Map<String, String>?> buildAuthHeaders([
    bool jsonContentType = false,
  ]) {
    return _storage.read(key: AppConfig.storageTokenKey).then((token) {
      if (token == null || token.isEmpty) throw Exception('Nicht angemeldet');

      Map<String, String> headers = {'Authorization': 'Bearer $token'};

      if (jsonContentType) headers['Content-Type'] = 'application/json';

      return headers;
    });
  }

  @override
  Future<http.Response> get(
    String path, {
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'Http Error',
  }) {
    return buildAuthHeaders(false)
        .then((headers) {
          return http.get(
            Uri.parse('${ApiServiceBase.baseUrl}$path'),
            headers: headers,
          );
        })
        .then(_fakeLatency)
        .then((response) async {
          return await _filter(response, ok, error);
        });
  }

  @override
  Future<http.Response> post(
    String path, {
    dynamic body,
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'Http Error',
  }) {
    return buildAuthHeaders(body != null)
        .then((headers) {
          return http.post(
            Uri.parse('${ApiServiceBase.baseUrl}$path'),
            headers: headers,
            body: body != null ? jsonEncode(body) : null
          );
        })
        .then(_fakeLatency)
        .then((response) async {
          return await _filter(response, ok, error);
        });
  }

  @override
  Future<http.Response> put(
    String path, {
    dynamic body,
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'Http Error',
  }) {
    return buildAuthHeaders(body != null)
        .then((headers) {
          return http.put(
            Uri.parse('${ApiServiceBase.baseUrl}$path'),
            headers: headers,
            body: body != null ? jsonEncode(body) : null
          );
        })
        .then(_fakeLatency)
        .then((response) async {
          return await _filter(response, ok, error);
        });
  }

  @override
  Future<http.Response> delete(
    String path, {
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'Http Error',
  }) {
    return buildAuthHeaders(false)
        .then((headers) {
          return http.delete(
            Uri.parse('${ApiServiceBase.baseUrl}$path'),
            headers: headers,
          );
        })
        .then(_fakeLatency)
        .then((response) async {
          return await _filter(response, ok, error);
        });
  }

  // introduces a fake latency for debugging the ui
  // and simulating bad internet connection
  Future<http.Response> _fakeLatency(http.Response response) {
    if (kDebugMode && AppConfig.simulateLatency) {
      return Future.delayed(AppConfig.simulatedLatency, () {return response; });
    }  else {
      return Future.value(response);
    }
  }

  Future<http.Response> _filter(
    http.Response response,
    Set<int>? ok,
    String errorMsg,
  ) async {
    if (response.statusCode == HttpStatus.unauthorized) {
      await logout();
      throw SessionExpiredException();
    }

    if (ok != null && !ok.contains(response.statusCode)) {
      throw Exception('$errorMsg (Status: ${response.statusCode})');
    }

    return response;
  }

  @override
  FlutterSecureStorage getStorage() {
    return _storage;
  }

  @override
  String? serverMessage(http.Response response) {
    try {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic>) {
        final msg = (data['message'] ?? '').toString().trim();
        if (msg.isNotEmpty) return msg;
      }
    } catch (_) {}
    return null;
  }
}
