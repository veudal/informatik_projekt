import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:informatik_projekt/services/api_service_base.dart';
import 'package:informatik_projekt/services/exceptions/api_exception.dart';
import 'package:informatik_projekt/services/exceptions/family_join_exception.dart';
import 'package:informatik_projekt/services/exceptions/session_expired_exception.dart';

import '../../models/family.dart';
import '../session_cache.dart';

mixin FamilyService on ApiServiceBase {
  Future<Family?> getFamily() async {
    // Fetched once by the splash screen; later callers reuse the cached one.
    final cached = SessionCache.family;
    if (cached != null) return cached;

    final response = await get(
      '/family',
      ok: {HttpStatus.ok, HttpStatus.noContent, HttpStatus.notFound},
      error: 'Failed to load family',
    );
    if (response.statusCode != HttpStatus.ok) return null;

    final body = response.body.trim();
    if (body.isEmpty || body == 'null') return null;

    final decoded = jsonDecode(body);
    if (decoded == null) return null;

    final Family family;
    if (decoded is List) {
      if (decoded.isEmpty) return null;
      family = Family.fromJson(decoded.first);
    } else if (decoded is Map<String, dynamic>) {
      family = Family.fromJson(decoded);
    } else {
      throw const FormatException('Unexpected family data from server');
    }

    SessionCache.setFamily(family);
    return family;
  }

  Future<Family> createFamily(String name, String description) async {
    final response = await post(
      '/families',
      body: {'name': name, 'description': description},
      ok: null,
    );
    if (ApiServiceBase.okOrCreated.contains(response.statusCode)) {
      final family = Family.fromJson(jsonDecode(response.body));
      SessionCache.setFamily(family);
      return family;
    }

    var message = 'Failed to create family';
    if (response.body.isNotEmpty) {
      final data = jsonDecode(response.body);
      if (data is Map<String, dynamic> && data['message'] is String) {
        message = data['message'] as String;
      }
    }
    throw Exception('$message (Status: ${response.statusCode})');
  }

  Future<void> joinFamily(String familyId) async {
    final http.Response response;
    try {
      response = await post('/families/$familyId/join', ok: null);
    } on SessionExpiredException {
      rethrow;
    } catch (error) {
      throw FamilyJoinException(
        'Network error while joining the family: $error',
      );
    }

    switch (response.statusCode) {
      case HttpStatus.ok || HttpStatus.created || HttpStatus.noContent:
        SessionCache.clear(); // membership changed, cached data is stale
        return;
      case HttpStatus.notFound:
        throw FamilyJoinException(
          'No family was found for this code. '
          'Please double-check the QR code.',
        );
      case HttpStatus.conflict:
        throw FamilyJoinException('You are already a member of this family.');
      default:
        throw FamilyJoinException(
          'Diese Familie konnte nicht beigetreten werden '
          '(Status: ${response.statusCode}).',
        );
    }
  }

  /// Removes the user from their current family (`/families/leave`).
  ///
  /// Throws [ApiException] with a user-friendly message on failure. On
  /// success the session cache is cleared, because every cached family
  /// datum becomes stale once the membership ends.
  Future<void> leaveFamily() async {
    final http.Response response;
    try {
      response = await post('/families/leave', ok: null);
    } on SessionExpiredException {
      rethrow;
    } catch (error) {
      throw ApiException(
        'Netzwerkfehler beim Verlassen der Familie: $error',
        0,
      );
    }

    switch (response.statusCode) {
      case HttpStatus.ok || HttpStatus.noContent:
        // The membership ended, cached data is stale.
        SessionCache.clear();
        return;
      case HttpStatus.badRequest:
        throw ApiException('Du gehörst keiner Familie an.', HttpStatus.badRequest);
      case HttpStatus.conflict:
        throw ApiException(
          'Du bist der letzte Admin der Familie. Übertrage deine '
          'Admin-Rechte auf ein anderes Mitglied, bevor du gehst.',
          HttpStatus.conflict,
        );
      default:
        throw ApiException(
          'Familie konnte nicht verlassen werden '
          '(Status: ${response.statusCode}).',
          response.statusCode,
        );
    }
  }
}
