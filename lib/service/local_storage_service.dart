import 'dart:convert';

import 'package:anjus_duties/models/roster.dart';
import 'package:shared_preferences/shared_preferences.dart';

// The key 'users' belongs to versions that stored Google Sheet IDs.
const _rostersKey = 'rosters';
const _sessionKey = 'session';

/// Picks up changes made by another isolate.
Future<void> reloadStorage() async =>
    (await SharedPreferences.getInstance()).reload();

Future<List<Roster>> loadRosters() async {
  final prefs = await SharedPreferences.getInstance();
  final stored = prefs.getString(_rostersKey);
  if (stored == null) return [];
  return [
    for (final json in jsonDecode(stored) as List)
      Roster.fromJson(json as Map<String, dynamic>)
  ];
}

Future<void> saveRosters(List<Roster> rosters) async {
  final prefs = await SharedPreferences.getInstance();
  await prefs.setString(_rostersKey, jsonEncode(rosters));
}

Future<String?> loadSessionToken() async =>
    (await SharedPreferences.getInstance()).getString(_sessionKey);

Future<void> saveSessionToken(String token) async =>
    (await SharedPreferences.getInstance()).setString(_sessionKey, token);

Future<void> clearSessionToken() async =>
    (await SharedPreferences.getInstance()).remove(_sessionKey);
