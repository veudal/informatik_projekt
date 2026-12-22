import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:informatik_projekt/config/app_config.dart';

// get, post, put, delete perform authorized requests
// if ok is set to null, the caller is responsible for
// running http status checks
abstract class ApiServiceBase extends JsonUtils {
  static const String baseUrl = AppConfig.apiBaseUrl;
  static const jsonHeader = {'Content-Type': 'application/json'};
  static const okOrCreated = {HttpStatus.ok, HttpStatus.created};

  FlutterSecureStorage getStorage();

  Future<Map<String, String>?> buildAuthHeaders([bool jsonContentType = false]);

  Future<http.Response> get(
    String path, {
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'Http GET Error',
  });

  Future<http.Response> post(
    String path, {
    dynamic body,
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'Http POST Error',
  });

  Future<http.Response> put(
    String path, {
    dynamic body,
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'Http PUT Error',
  });

  Future<http.Response> delete(
    String path, {
    Set<int>? ok = const {HttpStatus.ok},
    String error = 'Http DELETE Error',
  });

  String? serverMessage(http.Response response);
}

class JsonUtils {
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

  Map<String, dynamic> jsonMap(http.Response response) {
    return jsonDecode(response.body) as Map<String, dynamic>;
  }
}
