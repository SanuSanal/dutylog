import 'dart:convert';

import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:anjus_duties/service/widget_service.dart';
import 'package:anjus_duties/util/utils.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

const owned = Roster.owned(id: 'r1', name: 'Anju');
const shared = Roster.shared(name: 'Bob', shareToken: 't', isHome: true);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final today = toIsoDate(DateTime.now());

  late bool hasWidget;
  late String? saved;
  late int requests;
  late http.Response Function(http.Request) respond;

  List<dynamic> cards() => jsonDecode(saved!)['rosters'] as List;

  setUp(() async {
    hasWidget = true;
    saved = null;
    requests = 0;
    respond = (_) => http.Response(
        '{"duties": [{"date": "$today", "type": "N", "comment": ""}]}', 200);
    DutyApi.instance = DutyApi(MockClient((request) async {
      requests++;
      return respond(request);
    }));
    SharedPreferences.setMockInitialValues({'session': 's'});
    await saveRosters([owned, shared]);

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('home_widget'),
            (call) async {
      switch (call.method) {
        case 'getInstalledWidgets':
          return hasWidget
              ? [
                  {'widgetId': 1}
                ]
              : [];
        case 'getWidgetData':
          return saved;
        case 'saveWidgetData':
          saved = call.arguments['data'] as String;
      }
      return true;
    });
  });

  test('saves every roster, the home roster first', () async {
    await refreshWidget();

    expect(cards().map((card) => card['name']), ['Bob', 'Anju']);
    expect(cards().map((card) => card['index']), [1, 0]);
    expect(cards().first['duties']['days'], {today: 'N'});
    expect(jsonDecode(saved!)['types']['N']['label'], 'Night duty');
  });

  test('shows nicknames', () async {
    await saveRosters([shared.withNickname('Brother')]);
    await refreshWidget();
    expect(cards().single['name'], 'Brother');
  });

  test('fetches nothing without a widget', () async {
    hasWidget = false;
    await refreshWidget();

    expect(requests, 0);
    expect(saved, isNull);
  });

  test('keeps the saved duties when offline', () async {
    await refreshWidget();
    respond = (_) => throw http.ClientException('offline');
    await refreshWidget();

    expect(cards().first['duties']['days'], {today: 'N'});
  });

  test('forgets duties that are no longer shared', () async {
    await refreshWidget();
    respond = (_) => http.Response('{"error": "This link was removed."}', 404);
    await refreshWidget();

    expect(cards().first['duties'], isNull);
  });

  test('forgets removed rosters even when offline', () async {
    await refreshWidget();
    await saveRosters([shared]);
    respond = (_) => throw http.ClientException('offline');
    await refreshWidget();

    expect(cards().map((card) => card['name']), ['Bob']);
  });

  test('reads only its own links', () {
    expect(rosterIndexFromWidgetLink(Uri.parse('dutylog://roster/2')), 2);
    expect(rosterIndexFromWidgetLink(Uri.parse('https://x.app/save')), isNull);
  });
}
