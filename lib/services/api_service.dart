import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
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

import '../config/app_config.dart';
import '../models/task.dart';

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
  final storage = const FlutterSecureStorage();
  static const String baseUrl = AppConfig.apiBaseUrl;

  static const _jsonHeader = {'Content-Type': 'application/json'};

  @override
  Future<Map<String, String>> authorizationHeaders({
    bool includeJsonContentType = false,
  }) async {
    final token = await storage.read(key: AppConfig.storageTokenKey);
    if (token == null || token.isEmpty) throw Exception('Nicht angemeldet');

    return {
      'Authorization': 'Bearer $token',
      if (includeJsonContentType) ..._jsonHeader,
    };
  }

  // Auth request; logs out on 401. ok: null = caller checks status.
  @override
  Future<http.Response> call(
    String method,
    String path, {
    Object? body,
    Set<int>? ok = const {200},
    String error = 'HTTP Error',
  }) async {
    final uri = Uri.parse('$baseUrl$path');
    final hasBody = method == 'POST' || method == 'PUT';
    final headers = await authorizationHeaders(includeJsonContentType: hasBody);
    final json = body == null ? null : jsonEncode(body);
    final response = await switch (method) {
      'POST' => http.post(uri, headers: headers, body: json),
      'PUT' => http.put(uri, headers: headers, body: json),
      'DELETE' => http.delete(uri, headers: headers),
      _ => http.get(uri, headers: headers),
    };

    if (response.statusCode == 401) {
      await logout();
      throw SessionExpiredException();
    }
    if (ok != null && !ok.contains(response.statusCode)) {
      throw Exception('$error (Status: ${response.statusCode})');
    }
    return response;
  }

  @override
  List<Map<String, dynamic>> jsonList(
    http.Response response,
    String what, {
    bool lenient = false,
  }) {
    final decoded = jsonDecode(response.body);
    final error = FormatException('Unexpected $what data from server');
    if (decoded is! List) throw error;
    if (lenient) return decoded.whereType<Map<String, dynamic>>().toList();
    return decoded
        .map((e) => e is Map<String, dynamic> ? e : throw error)
        .toList();
  }

  @override
  Map<String, dynamic> jsonMap(http.Response response) {
    return jsonDecode(response.body) as Map<String, dynamic>;
  }

  @override
  FlutterSecureStorage getStorage() {
    return storage;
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

  @override
  String errorMessage(http.Response response) {
    final message = serverMessage(response);
    if (message != null) return message;

    return switch (response.statusCode) {
      400 => 'Ungültiger Betrag oder nicht genügend Guthaben.',
      403 => 'Du darfst in dieses Ziel nicht einzahlen.',
      404 => 'Ziel oder Konto wurde nicht gefunden.',
      >= 500 => 'Serverfehler. Bitte versuche es später erneut.',
      _ => 'Einzahlung fehlgeschlagen (Status: ${response.statusCode}).',
    };
  }

  @override
  Future<String?> readToken() {
    return storage.read(key: AppConfig.storageTokenKey);
  }
}
