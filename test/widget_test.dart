import 'dart:convert';

import 'package:anjus_duties/config.dart';
import 'package:anjus_duties/main.dart';
import 'package:anjus_duties/models/duty_type.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/screens/duty_calendar_page.dart';
import 'package:anjus_duties/screens/edit_duty_page.dart';
import 'package:anjus_duties/screens/home_page.dart';
import 'package:anjus_duties/screens/rosters_page.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:anjus_duties/util/utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

const owned = Roster.owned(id: 'r1', name: 'Anju');
const shared = Roster.shared(name: 'Bob', shareToken: 't');

class FakeLauncher extends Fake
    with MockPlatformInterfaceMixin
    implements UrlLauncherPlatform {
  String? opened;
  PreferredLaunchMode? mode;
  bool succeeds = true;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    opened = url;
    mode = options.mode;
    return succeeds;
  }
}

class FakeGoogle extends Fake
    with MockPlatformInterfaceMixin
    implements GoogleSignInPlatform {
  bool disconnected = false;

  @override
  Stream<AuthenticationEvent>? get authenticationEvents => null;

  @override
  Future<void> init(InitParameters params) async {}

  @override
  Future<void> disconnect(DisconnectParams params) async => disconnected = true;
}

void main() {
  late List<http.Request> requests;
  late http.Response Function(http.Request) respond;

  setUp(() {
    requests = [];
    respond = (_) => http.Response('{"duties": [], "rosters": []}', 200);
    DutyApi.instance = DutyApi(MockClient((request) async {
      requests.add(request);
      return respond(request);
    }));
    SharedPreferences.setMockInitialValues({'session': 's'});
  });

  testWidgets('App builds without throwing', (WidgetTester tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('home shows a saved shared roster', (tester) async {
    SharedPreferences.setMockInitialValues({
      'rosters': jsonEncode([shared])
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text("Bob's duties"), findsOneWidget);
    // Nothing has been added to it, so every day is off.
    expect(find.text('Off day'), findsOneWidget);
    expect(find.text('No upcoming duty.'), findsOneWidget);
  });

  testWidgets('home shows the longest nickname in full', (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({
      'rosters': jsonEncode([shared.withNickname('Mmmmmmmmmmmm')])
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final title = find.text("Mmmmmmmmmmmm's duties");
    expect(
        tester.renderObject<RenderParagraph>(title).didExceedMaxLines, isFalse);
    expect(tester.getRect(title).right,
        lessThanOrEqualTo(tester.getRect(find.byTooltip('Share duty')).left));
  });

  testWidgets('swiping works on an error page', (tester) async {
    SharedPreferences.setMockInitialValues({
      'rosters': jsonEncode([
        shared,
        const Roster.shared(name: 'Eve', shareToken: 'e'),
      ])
    });
    respond = (_) => http.Response('{"error": "Nope"}', 403);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Nope'), findsOneWidget);
    await tester.flingFrom(const Offset(600, 500), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text("Eve's duties"), findsOneWidget);
  });

  testWidgets('home names today, the next duty and the week', (tester) async {
    SharedPreferences.setMockInitialValues({
      'session': 's',
      'rosters': jsonEncode([shared, owned]),
    });
    final today = dayOf(DateTime.now());
    respond = (_) => http.Response(
        jsonEncode({
          'rosters': [
            {'id': 'r1', 'name': 'Anju'}
          ],
          'duties': [
            {'date': toIsoDate(today), 'type': 'N', 'comment': ''},
            {
              'date': toIsoDate(today.add(const Duration(days: 2))),
              'type': 'E',
              'comment': ''
            },
          ],
        }),
        200);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Night duty'), findsOneWidget);
    expect(find.text('Next: Evening duty'), findsOneWidget);
    expect(find.byIcon(DutyType.off.icon), findsNWidgets(5));

    await tester.tap(find.widgetWithText(ChoiceChip, 'Anju'));
    await tester.pumpAndSettle();
    expect(find.text("Anju's duties"), findsOneWidget);
  });

  testWidgets('every page fits a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    // Pages that overflow throw, which fails the test.
    for (final rosters in [
      <Roster>[],
      [owned, shared]
    ]) {
      SharedPreferences.setMockInitialValues(
          {'session': 's', 'rosters': jsonEncode(rosters)});
      respond = (_) => http.Response(
          jsonEncode({
            'rosters': [
              if (rosters.isNotEmpty) {'id': 'r1', 'name': 'Anju'}
            ],
            'duties': [
              {
                'date': toIsoDate(DateTime.now()),
                'type': 'E',
                'comment': 'Swapped with Priya'
              }
            ],
          }),
          200);
      for (final page in <Widget>[
        const HomePage(),
        const RostersPage(),
        const DutyCalendarPage(roster: owned),
        EditDutyPage(
            editingDate: DateTime.utc(2026, 9, 30),
            dutyType: 'E',
            comment: 'Swapped',
            roster: owned),
      ]) {
        await tester.pumpWidget(MaterialApp(key: UniqueKey(), home: page));
        await tester.pumpAndSettle();
      }
    }
  });

  Future<void> openCalendarAndTapDay(WidgetTester tester, Roster roster) async {
    await tester
        .pumpWidget(MaterialApp(home: DutyCalendarPage(roster: roster)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15'));
    await tester.pumpAndSettle();
  }

  testWidgets('an owner can edit a day', (tester) async {
    await openCalendarAndTapDay(tester, owned);
    await tester.tap(find.text('Night'));
    await tester.enterText(find.byType(TextField), 'Swap');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final put = requests.singleWhere((r) => r.method == 'PUT');
    expect(put.url.path, endsWith('-15'));
    expect(jsonDecode(put.body), {'type': 'N', 'comment': 'Swap'});
    expect(find.byType(EditDutyPage), findsNothing);
  });

  testWidgets('home shows a duty just added in the calendar', (tester) async {
    SharedPreferences.setMockInitialValues({
      'session': 's',
      'rosters': jsonEncode([owned])
    });
    final now = DateTime.now();
    final today = toIsoDate(dayOf(now));
    var duties = <Map<String, String>>[];
    respond = (request) {
      if (request.method == 'PUT') {
        duties = [
          {'date': today, 'type': 'N', 'comment': ''}
        ];
      }
      return http.Response(
          jsonEncode({
            'duties': duties,
            'rosters': [
              {'id': owned.id, 'name': owned.name}
            ]
          }),
          200);
    };
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Off day'), findsOneWidget);

    await tester.tap(find.text('Open calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('${now.day}'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Night'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Night duty'), findsOneWidget);
  });

  testWidgets('a failed save keeps the edit page open', (tester) async {
    await openCalendarAndTapDay(tester, owned);
    respond = (_) => http.Response('{"error": "Nope"}', 500);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.byType(EditDutyPage), findsOneWidget);
    expect(find.text('Nope'), findsOneWidget);
  });

  testWidgets('a viewer cannot edit', (tester) async {
    await openCalendarAndTapDay(tester, shared);
    expect(find.byType(EditDutyPage), findsNothing);
  });

  testWidgets('calendar shows errors instead of an empty month',
      (tester) async {
    respond = (_) => http.Response('{"error": "Nope"}', 500);
    await tester
        .pumpWidget(const MaterialApp(home: DutyCalendarPage(roster: owned)));
    await tester.pumpAndSettle();
    expect(find.text('Nope'), findsOneWidget);
  });

  group('delete account', () {
    late FakeGoogle google;

    Future<void> openRosters(WidgetTester tester) async {
      GoogleSignInPlatform.instance = google = FakeGoogle();
      SharedPreferences.setMockInitialValues({
        'session': 's',
        'rosters': jsonEncode([owned, shared]),
      });
      await tester.pumpWidget(const MaterialApp(home: RostersPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete account'));
      await tester.pumpAndSettle();
    }

    final confirm = find.descendant(
        of: find.byType(AlertDialog), matching: find.text('Delete account'));

    testWidgets('removes everything but rosters others shared', (tester) async {
      await openRosters(tester);
      respond = (_) => http.Response('', 204);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(requests.single.method, 'DELETE');
      expect(requests.single.url.path, '/api/account');
      expect(google.disconnected, isTrue);
      expect(await loadSessionToken(), isNull);
      expect((await loadRosters()).single.name, 'Bob');
      expect(find.text('Account deleted.'), findsOneWidget);
      expect(find.text('Sign in with Google'), findsOneWidget);
    });

    testWidgets('does nothing when cancelled', (tester) async {
      await openRosters(tester);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(requests, isEmpty);
    });

    testWidgets('keeps the account when the server fails', (tester) async {
      await openRosters(tester);
      respond = (_) => http.Response('{"error": "Nope"}', 500);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('Nope'), findsOneWidget);
      expect(google.disconnected, isFalse);
      expect(await loadSessionToken(), 's');
      expect(await loadRosters(), hasLength(2));
    });
  });

  testWidgets('opens the privacy policy in the browser', (tester) async {
    final launcher = UrlLauncherPlatform.instance = FakeLauncher();
    await tester.pumpWidget(const MaterialApp(home: RostersPage()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(launcher.opened, privacyPolicyUrl);
    expect(launcher.mode, PreferredLaunchMode.externalApplication);
    expect(find.textContaining('Could not open'), findsNothing);

    launcher.succeeds = false;
    await tester.tap(find.text('Privacy policy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not open'), findsOneWidget);
  });

  testWidgets('signed-out users can view but are asked to sign in to create',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'rosters': jsonEncode([shared])
    });
    await tester.pumpWidget(const MaterialApp(home: RostersPage()));
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.text('Shared with you'), findsOneWidget);
    expect(find.byIcon(Icons.share_rounded), findsNothing);
    expect(find.text('Delete account'), findsNothing);
    expect(find.text('Privacy policy'), findsOneWidget);
  });

  testWidgets('a shared roster can be renamed and named back', (tester) async {
    SharedPreferences.setMockInitialValues({
      'rosters': jsonEncode([owned, shared])
    });
    await tester.pumpWidget(const MaterialApp(home: RostersPage()));
    await tester.pumpAndSettle();
    // Only rosters shared by others.
    Future<void> rename(String nickname) async {
      await tester.tap(find.byTooltip('Rename'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          nickname);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
    }

    await rename('Brother');
    expect(find.text('Brother'), findsOneWidget);
    expect(find.text('Shared as Bob'), findsOneWidget);
    expect((await loadRosters()).last.name, 'Bob');

    await rename('  ');
    expect(find.text('Bob'), findsOneWidget);
    expect(find.text('Shared as Bob'), findsNothing);
    expect((await loadRosters()).last.nickname, isNull);
  });
}
