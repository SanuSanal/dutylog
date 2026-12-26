import 'dart:convert';

import 'package:anjus_duties/config.dart';
import 'package:anjus_duties/models/duty.dart';
import 'package:anjus_duties/models/duty_data.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const owned = Roster.owned(id: 'r1', name: 'Anju');
const shared = Roster.shared(name: 'Anju', shareToken: 'old');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('DutyData', () {
    final today = DateTime.utc(2026, 12, 31);
    Duty duty(DateTime date, String type) => Duty(date, type, '');

    test('finds the next duty in the following month', () {
      final data = DutyData.fromDuties([
        duty(today, 'N'),
        duty(DateTime.utc(2027, 1, 1), 'O'),
        duty(DateTime.utc(2027, 1, 2), 'M'),
      ], today);
      expect(data.todaysDutyType, 'N');
      expect(data.nextDuty, 'Saturday, January 2, 2027');
      expect(data.nextDutyType, 'M');
    });

    test('tells an off day from an empty roster', () {
      final later = duty(DateTime.utc(2027, 1, 2), 'M');
      expect(DutyData.fromDuties([later], today).todaysDutyType, 'O');
      final empty = DutyData.fromDuties([], today);
      expect(empty.todaysDutyType, 'O');
      expect(empty.week, List.filled(7, 'O'));
    });
  });

  group('rosters', () {
    test('merge keeps shared rosters and the home choice', () {
      final merged = mergeOwnedRosters(
        [owned.withHome(true), shared],
        [const Roster.owned(id: 'r2', name: 'New'), owned],
      );
      expect(merged.map((r) => r.id), ['r2', 'r1', null]);
      expect(merged.map((r) => r.isHome), [false, true, false]);
    });

    test('a new link replaces only the old link of that name', () {
      const newer = Roster.shared(name: 'Anju', shareToken: 'new');
      final result = addSharedRoster([owned, shared.withHome(true)], newer);
      expect(result, hasLength(2));
      expect(result[0].id, 'r1');
      expect(result[1].shareToken, 'new');
      expect(result[1].isHome, isTrue);
    });
  });

  group('DutyApi', () {
    late List<http.Request> requests;

    DutyApi apiReturning(int status, Object? body) =>
        DutyApi(MockClient((request) async {
          requests.add(request);
          return http.Response.bytes(
              body == null ? [] : utf8.encode(jsonEncode(body)), status);
        }));

    setUp(() {
      requests = [];
      SharedPreferences.setMockInitialValues({'session': 'secret'});
    });

    test('reads duties as UTC days', () async {
      final api = apiReturning(200, {
        'duties': [
          {'date': '2026-12-25', 'type': 'D', 'comment': 'Päivä'}
        ]
      });
      final duties = await api.fetchDuties(
          owned, DateTime(2026, 12, 1), DateTime(2026, 12, 31));
      expect(duties.single.date, DateTime.utc(2026, 12, 25));
      expect(duties.single.comment, 'Päivä');
      expect(requests.single.url.path, '/api/rosters/r1/duties');
      expect(requests.single.url.query, 'from=2026-12-01&to=2026-12-31');
      expect(requests.single.headers['Authorization'], 'Bearer secret');
    });

    test('shared rosters send the share token, never the session', () async {
      final api = apiReturning(200, {'duties': []});
      await api.fetchDuties(shared, DateTime(2026), DateTime(2026));
      expect(requests.single.url.path, '/api/shared/duties');
      expect(requests.single.headers['Authorization'], 'Bearer old');
    });

    test('an expired session is forgotten', () async {
      final api = apiReturning(401, {'error': 'x'});
      await expectLater(api.fetchOwnedRosters(),
          throwsA(isA<ApiException>().having((e) => e.isSignedOut, '', true)));
      expect(await loadSessionToken(), isNull);
    });

    test('a revoked link shows the reason and keeps the session', () async {
      final api = apiReturning(403, {'error': 'This link is no longer shared'});
      await expectLater(
          api.fetchDuties(shared, DateTime(2026), DateTime(2026)),
          throwsA(isA<ApiException>()
              .having((e) => e.message, '', 'This link is no longer shared')));
      expect(await loadSessionToken(), 'secret');
    });

    test('network failures become a readable error', () async {
      final api = DutyApi(
          MockClient((_) async => throw http.ClientException('offline')));
      await expectLater(api.fetchOwnedRosters(), throwsA(isA<ApiException>()));
    });

    test('share links survive a round trip', () async {
      final api = apiReturning(201, {'token': 'a-b_c'});
      const roster = Roster.owned(id: 'r1', name: 'A & B');
      final link = await api.createShareLink(roster);
      expect(link.query, isNot(contains('a-b_c')));
      final opened = rosterFromShareLink(Uri.parse(link.toString()))!;
      expect(opened.name, 'A & B');
      expect(opened.shareToken, 'a-b_c');
    });

    test('old and unrelated links are ignored', () {
      const base = siteUrl;
      expect(
          rosterFromShareLink(Uri.parse('$base/save?name=A&apiKey=b')), isNull);
      expect(rosterFromShareLink(Uri.parse('$base/#token=b')), isNull);
    });
  });
}
