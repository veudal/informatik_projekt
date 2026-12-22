import 'dart:convert';
import 'dart:io';

import 'package:informatik_projekt/models/invitation_response.dart';
import 'package:informatik_projekt/models/invitation_status.dart';
import 'package:informatik_projekt/services/api_service_base.dart';

import '../session_cache.dart';

mixin InivtationService on ApiServiceBase {
  Future<String> createInvitation() async {
    return post(
      '/family/invite/create-invitation',
      ok: {HttpStatus.created},
    ).then((response) {
      return jsonMap(response)['id'] as String;
    });
  }

  Future<String?> pollJoinRequest(String id) {
    return get(
      '/family/invite/poll-redeemer/$id',
      ok: {HttpStatus.noContent, HttpStatus.ok},
    ).then((response) {
      if (response.statusCode == HttpStatus.noContent) {
        return null;
      }

      return jsonDecode(response.body)['display_name'] as String;
    });
  }

  Future<void> respondRedeemer(String id, InvitationResponse response) {
    return post(
      '/family/invite/respond-redeemer/$id',
      body: {'response': response.name.toUpperCase()},
    );
  }

  Future<void> redeem(String id) {
    return post('/family/invite/redeem/$id');
  }

  Future<InvitationStatus> pollStatus(String id) {
    return get(
      '/family/invite/poll-status/$id',
      ok: {HttpStatus.ok, HttpStatus.badRequest},
    ).then((response) {
      if (response.statusCode == HttpStatus.badRequest) {
        throw Exception(
          'The Request may be expired or already used by another user.',
        );
      }

      String status = jsonDecode(response.body)['status'] as String;

      return InvitationStatus.fromString(status) ??
          InvitationStatus.invalidated;
    });
  }

  void onJoinFamily() {
    // The user joined a family, cached data is stale.
    SessionCache.clear();
  }
}
