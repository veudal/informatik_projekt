import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:informatik_projekt/config/app_config.dart';

abstract class ApiServiceBase {
  static const String baseUrl = AppConfig.apiBaseUrl;
  static const jsonHeader = {'Content-Type': 'application/json'};
  static const okOrCreated = {200, 201};

  Future<String?> readToken();

  Future<http.Response> call(
    String method,
    String path, {
    Object? body,
    Set<int>? ok = const {200},
    String error = 'HTTP Error',
  });

  List<Map<String, dynamic>> jsonList(
    http.Response response,
    String what, {
    bool lenient = false,
  });

  Map<String, dynamic> jsonMap(http.Response response);

  String? serverMessage(http.Response response);

  String errorMessage(http.Response response);

  FlutterSecureStorage getStorage();

  Future<Map<String, String>> authorizationHeaders();
}
