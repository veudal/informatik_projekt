import '../models/family.dart';

/// In-memory cache for data that is needed on every app start.
///
/// The splash screen fetches it once; Home, Calendar and Savings reuse the
/// cached values instead of requesting the same endpoints again. Cleared on
/// logout and whenever the family membership changes.
class SessionCache {
  SessionCache._();

  static Family? _family;

  static final Map<String, List<Map<String, dynamic>>> _familyMembers = {};

  /// The user's family, if one was already loaded this session.
  static Family? get family => _family;

  static void setFamily(Family? value) => _family = value;

  /// Raw member list of [familyId], as returned by `/users/family`.
  static List<Map<String, dynamic>>? familyMembers(String familyId) =>
      _familyMembers[familyId];

  static void setFamilyMembers(
    String familyId,
    List<Map<String, dynamic>> members,
  ) {
    _familyMembers[familyId] = members;
  }

  /// Drops all cached data (logout, family change, ...).
  static void clear() {
    _family = null;
    _familyMembers.clear();
  }
}
