import 'dart:async';
import 'dart:convert';

import 'package:anjus_duties/config.dart';
import 'package:anjus_duties/main.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:app_links_platform_interface/app_links_platform_interface.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeLinks extends Fake
    with MockPlatformInterfaceMixin
    implements AppLinksPlatform {
  final opened = StreamController<Uri>.broadcast();

  @override
  Stream<Uri> get uriLinkStream => opened.stream;

  @override
  Stream<String> get stringLinkStream => opened.stream.map((uri) => '$uri');
}

void main() {
  // One test, as the plugin cannot reconnect cleanly between tests.
  testWidgets('a second roster of the same name can get a nickname',
      (tester) async {
    final links = FakeLinks();
    AppLinksPlatform.instance = links;
    DutyApi.instance = DutyApi(MockClient((request) async {
      final token = request.headers['Authorization']!.split(' ').last;
      final id = {'old': 'a', 'renewed': 'a', 'other': 'b'}[token];
      return http.Response(jsonEncode({'rosterId': id, 'duties': []}), 200);
    }));
    const first = Roster.shared(name: 'Anju', shareToken: 'old', isHome: true);

    Future<void> open(String token) async {
      links.opened.add(Uri.parse('$siteUrl/save?name=Anju#token=$token'));
      await tester.pumpAndSettle();
    }

    Future<List<(String, String?)>> saved() async =>
        [for (final r in await loadRosters()) (r.displayName, r.shareToken)];

    SharedPreferences.setMockInitialValues({
      'rosters': jsonEncode([first])
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();

    // The question can be skipped, and is asked only once.
    await open('other');
    expect(find.text('Another Anju'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    await open('other');
    expect(find.byType(AlertDialog), findsNothing);
    expect(await saved(), [('Anju', 'old'), ('Anju', 'other')]);

    // Names that already differ need no question.
    await saveRosters([first.withNickname('Ward 3')]);
    await open('other');
    expect(find.byType(AlertDialog), findsNothing);
    expect(await saved(), [('Ward 3', 'old'), ('Anju', 'other')]);

    await saveRosters([first]);
    await open('other');
    await tester.enterText(find.byType(TextField), ' Anju B ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text("Anju B's duties"), findsOneWidget);

    // A renewed link replaces the first roster only.
    await open('renewed');
    expect(find.byType(AlertDialog), findsNothing);
    expect(await saved(), [('Anju', 'renewed'), ('Anju B', 'other')]);
    expect((await loadRosters()).map((r) => r.isHome), [true, false]);
  });
}
