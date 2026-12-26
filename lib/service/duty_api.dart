import 'dart:async';
import 'dart:convert';

import 'package:anjus_duties/config.dart';
import 'package:anjus_duties/models/duty.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:anjus_duties/util/utils.dart';
import 'package:http/http.dart' as http;

/// Carries a message that can be shown to the user.
class ApiException implements Exception {
  final String message;
  final bool isSignedOut;

  /// The server did not answer.
  final bool isOffline;

  /// The share link was turned off, or its roster deleted.
  final bool isRevokedLink;

  const ApiException(this.message,
      {this.isSignedOut = false,
      this.isOffline = false,
      this.isRevokedLink = false});

  @override
  String toString() => message;
}

class DutyApi {
  final http.Client _client;

  DutyApi([http.Client? client]) : _client = client ?? http.Client();

  /// Replaced in tests.
  static DutyApi instance = DutyApi();

  /// Exchanges a Google ID token for a session, which is saved on the device.
  Future<void> signIn(String googleIdToken) async {
    final body = await _send('POST', '/auth/google',
        body: {'idToken': googleIdToken}, authenticate: false);
    await saveSessionToken(body['token'] as String);
  }

  Future<void> signOut() => _send('POST', '/auth/logout');

  /// Deletes the user and everything they own from the server.
  Future<void> deleteAccount() => _send('DELETE', '/account');

  Future<List<Roster>> fetchOwnedRosters() async {
    final body = await _send('GET', '/rosters');
    return [
      for (final json in body['rosters'] as List)
        Roster.owned(id: json['id'] as String, name: json['name'] as String)
    ];
  }

  Future<void> createRoster(String name) =>
      _send('POST', '/rosters', body: {'name': name});

  Future<void> deleteRoster(Roster roster) =>
      _send('DELETE', '/rosters/${roster.id}');

  /// Duties from [from] to [to], both included, in date order.
  Future<List<Duty>> fetchDuties(
      Roster roster, DateTime from, DateTime to) async {
    final range = 'from=${toIsoDate(from)}&to=${toIsoDate(to)}';
    final body = roster.isOwned
        ? await _send('GET', '/rosters/${roster.id}/duties?$range')
        : await _send('GET', '/shared/duties?$range', token: roster.shareToken);
    return [
      for (final json in body['duties'] as List)
        Duty.fromJson(json as Map<String, dynamic>)
    ];
  }

  /// The id of the roster that a share link belongs to.
  Future<String?> fetchSharedRosterId(String shareToken) async {
    final today = toIsoDate(DateTime.now());
    final body = await _send('GET', '/shared/duties?from=$today&to=$today',
        token: shareToken);
    return body['rosterId'] as String?;
  }

  Future<void> saveDuty(
          Roster roster, DateTime date, String type, String comment) =>
      _send('PUT', '/rosters/${roster.id}/duties/${toIsoDate(date)}',
          body: {'type': type, 'comment': comment});

  /// Creates a view-only link to [roster].
  Future<Uri> createShareLink(Roster roster) async {
    final body = await _send('POST', '/rosters/${roster.id}/shares');
    // The token is in the fragment, which browsers never send to the website.
    return Uri.parse(shareLinkBase).replace(
      queryParameters: {'name': roster.name},
      fragment: 'token=${body['token']}',
    );
  }

  Future<void> revokeShareLinks(Roster roster) =>
      _send('DELETE', '/rosters/${roster.id}/shares');

  Future<Map<String, dynamic>> _send(String method, String path,
      {Map<String, Object>? body,
      String? token,
      bool authenticate = true}) async {
    final usesSession = authenticate && token == null;
    if (usesSession) {
      token = await loadSessionToken();
      if (token == null) {
        throw const ApiException('Please sign in.', isSignedOut: true);
      }
    }

    final request = http.Request(method, Uri.parse('$apiBaseUrl$path'));
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
    } on Exception {
      throw const ApiException(
          'Could not reach DutyLog. Check your connection.',
          isOffline: true);
    }

    final json = _decode(response);
    if (response.statusCode >= 200 && response.statusCode < 300) return json;
    if (response.statusCode == 401 && usesSession) {
      await clearSessionToken();
      throw const ApiException('Please sign in again.', isSignedOut: true);
    }
    throw ApiException(
        json['error'] as String? ?? 'Something went wrong. Try again later.',
        isRevokedLink: response.statusCode == 403 && !usesSession);
  }

  static Map<String, dynamic> _decode(http.Response response) {
    try {
      final json = jsonDecode(utf8.decode(response.bodyBytes));
      if (json is Map<String, dynamic>) return json;
    } on FormatException {
      // Empty (204) or not from the API, such as an error page.
    }
    return {};
  }
}

/// Reads a link made by [DutyApi.createShareLink], or null for other links.
Roster? rosterFromShareLink(Uri link) {
  if (!link.pathSegments.contains('save')) return null;
  final name = link.queryParameters['name'] ?? '';
  final token = Uri.splitQueryString(link.fragment)['token'] ?? '';
  if (name.isEmpty || token.isEmpty) return null;
  return Roster.shared(name: name, shareToken: token);
}
