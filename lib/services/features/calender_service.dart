import 'dart:convert';

import 'package:informatik_projekt/services/api_service_base.dart';

import '../../models/calendar_entry.dart';
import '../../models/goal.dart';
import '../session_cache.dart';

mixin CalenderService on ApiServiceBase {
  // In-flight member-list requests, so parallel callers (Home, Savings and
  // the Calendar) share one request instead of three.
  static final Map<String, Future<List<Map<String, dynamic>>>>
  _pendingFamilyMembers = {};

  /// The calendar and the member names are derived from the same endpoint.
  /// It is fetched once and cached; parallel callers share one request.
  Future<List<Map<String, dynamic>>> _familyMembers(
    String familyId, {
    bool fresh = false,
  }) {
    if (fresh) return _fetchFamilyMembers(familyId);
    final cached = SessionCache.familyMembers(familyId);
    if (cached != null) return Future.value(cached);

    return _pendingFamilyMembers.putIfAbsent(familyId, () {
      return _fetchFamilyMembers(familyId).whenComplete(() {
        _pendingFamilyMembers.remove(familyId);
      });
    });
  }

  Future<List<Map<String, dynamic>>> _fetchFamilyMembers(
    String familyId,
  ) async {
    final response = await get(
      '/users/family/$familyId',
      error: 'Fehler beim Laden der Familienmitglieder',
    );
    final decoded = jsonDecode(response.body);
    final members = decoded is List
        ? decoded.whereType<Map<String, dynamic>>().toList()
        : <Map<String, dynamic>>[];
    SessionCache.setFamilyMembers(familyId, members);
    return members;
  }

  /// [fresh]: am Zwischenspeicher vorbei, z. B. wenn jemand neu dazukam.
  Future<Map<String, String>> getFamilyMemberNames(
    String familyId, {
    bool fresh = false,
  }) async {
    final members = await _familyMembers(familyId, fresh: fresh);
    final names = <String, String>{};
    for (final user in members) {
      final id = user['id']?.toString();
      if (id == null) continue;
      final firstName = user['firstName']?.toString().trim() ?? '';
      final displayName = user['displayName']?.toString().trim() ?? '';
      names[id] = firstName.isNotEmpty ? firstName : displayName;
    }
    return names;
  }

  Future<List<CalendarEntry>> getCalendarEntries(String familyId) async {
    final members = await _familyMembers(familyId);
    return members
        .where((member) => member['birthDate'] != null)
        .map(CalendarEntry.fromMember)
        .toList();
  }

  /// Deadlines of all goals of the family that have one.
  Future<List<CalendarEntry>> getGoalDeadlineEntries(String familyId) async {
    final goals = await getGoalsForFamily(familyId);
    return goals
        .where((goal) => goal.deadline != null)
        .map(CalendarEntry.fromGoal)
        .toList();
  }

  Future<List<Goal>> getGoalsForFamily(String familyId) async {
    final response = await get(
      '/goals/family/$familyId',
      error: 'Fehler beim Laden der Ziele',
    );
    return jsonList(
      response,
      'goal',
      lenient: true,
    ).map(Goal.fromJson).toList();
  }
}
