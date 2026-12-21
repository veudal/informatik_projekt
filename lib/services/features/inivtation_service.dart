import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:informatik_projekt/models/invitation_response.dart';
import 'package:informatik_projekt/models/invitation_status.dart';
import 'package:informatik_projekt/services/api_service_base.dart';

import '../session_cache.dart';

mixin InivtationService on ApiServiceBase {
  Future<String> createInvitation() async {
    final response = await call(
      'POST',
      '/family/invite/create-invitation',
      ok: {201},
    );
    return jsonMap(response)['id'] as String;
  }

  Future<String?> pollJoinRequest(String id) {
    return readToken()
        .then((token) {
          return http.get(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/invite/poll-redeemer/$id',
            ),
            headers: {'Authorization': 'Bearer $token'},
          );
        })
        .then((response) {
          if (response.statusCode == HttpStatus.noContent) {
            return null;
          } else if (response.statusCode == HttpStatus.ok) {
            return jsonDecode(response.body)['display_name'] as String;
          } else {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<void> respondRedeemer(String id, InvitationResponse response) {
    return readToken()
        .then((token) {
          return http.post(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/invite/respond-redeemer/$id',
            ),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $token',
            },
            body: jsonEncode({'response': response.name.toUpperCase()}),
          );
        })
        .then((response) {
          if (response.statusCode != HttpStatus.ok) {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }

  Future<void> redeem(String id) async {
    await call('POST', '/family/invite/redeem/$id');
    // The user joined a family, cached data is stale.
    SessionCache.clear();
  }

  Future<InvitationStatus> pollStatus(String id) {
    return readToken()
        .then((token) {
          return http.get(
            Uri.parse(
              '${ApiServiceBase.baseUrl}/family/invite/poll-status/$id',
            ),
            headers: {'Authorization': 'Bearer $token'},
          );
        })
        .then((response) {
          if (response.statusCode == HttpStatus.ok) {
            String status = jsonDecode(response.body)['status'] as String;

            return InvitationStatus.fromString(status) ??
                InvitationStatus.invalidated;
          } else if (response.statusCode == HttpStatus.badRequest) {
            throw Exception(
              'The Request may be expired or already used by another user.',
            );
          } else {
            throw Exception('HTTP Error ${response.statusCode}');
          }
        });
  }
}
