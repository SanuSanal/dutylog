import 'dart:convert';

import 'package:anjus_duties/models/duty_type.dart';
import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';
import 'package:anjus_duties/util/utils.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:home_widget/home_widget.dart';

/// The Kotlin class that draws the widget and reads what is saved here.
const _widgetClass = 'com.unidexis.dutylog.DutyWidget';
const _dataKey = 'duties';

/// How long the widget keeps working without a connection.
const _daysSaved = 60;

/// Lets the widget ask for newer duties while the app is closed.
Future<void> registerWidgetRefresh() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await HomeWidget.registerInteractivityCallback(_refreshInBackground);
  } on MissingPluginException {
    // In tests.
  }
}

@pragma('vm:entry-point')
Future<void> _refreshInBackground(Uri? _) async {
  // The background isolate outlives a refresh, and the app may have changed
  // the rosters since the last one.
  await reloadStorage();
  await refreshWidget();
}

/// Saves the duties of every roster for the widget. Does nothing if the user
/// has no widget.
Future<void> refreshWidget() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  try {
    if ((await HomeWidget.getInstalledWidgets()).isEmpty) return;
  } on MissingPluginException {
    return; // In tests.
  }

  final rosters = await loadRosters();
  final saved = await _loadSaved();
  final today = dayOf(DateTime.now());
  final until = today.add(const Duration(days: _daysSaved));

  // First remove rosters that are gone, which must not wait for the network.
  await _save(rosters, saved);

  final fetched = await Future.wait([
    for (final roster in rosters)
      _fetch(roster, today, until, saved[_keyOf(roster)])
  ]);
  await _save(rosters, {
    for (final (index, roster) in rosters.indexed)
      if (fetched[index] case final duties?) _keyOf(roster): duties
  });
}

/// The position in the saved list of the roster tapped on the widget, or null
/// for other links.
int? rosterIndexFromWidgetLink(Uri link) =>
    link.scheme == 'dutylog' && link.host == 'roster'
        ? int.tryParse(link.pathSegments.firstOrNull ?? '')
        : null;

String _keyOf(Roster roster) => roster.id ?? roster.shareToken!;

Future<Map<String, dynamic>?> _fetch(Roster roster, DateTime from, DateTime to,
    Map<String, dynamic>? saved) async {
  try {
    final duties = await DutyApi.instance.fetchDuties(roster, from, to);
    return {
      'until': toIsoDate(to),
      'days': {for (final duty in duties) toIsoDate(duty.date): duty.type},
    };
  } on ApiException catch (e) {
    // Duties we may no longer see, such as after sharing stopped, must go.
    return e.isOffline ? saved : null;
  }
}

Future<Map<String, Map<String, dynamic>>> _loadSaved() async {
  final stored = await HomeWidget.getWidgetData<String>(_dataKey);
  if (stored == null) return {};
  return {
    for (final roster in jsonDecode(stored)['rosters'] as List)
      if (roster['duties'] != null)
        roster['key'] as String: roster['duties'] as Map<String, dynamic>
  };
}

Future<void> _save(
    List<Roster> rosters, Map<String, Map<String, dynamic>> duties) async {
  final cards = [
    for (final (index, roster) in rosters.indexed)
      {
        'key': _keyOf(roster),
        'index': index,
        'name': roster.displayName,
        'duties': duties[_keyOf(roster)],
      }
  ];
  // The home roster comes first, as in the app.
  final home = rosters.indexWhere((roster) => roster.isHome);
  if (home > 0) cards.insert(0, cards.removeAt(home));

  await HomeWidget.saveWidgetData(
      _dataKey,
      jsonEncode({
        'types': {
          for (final type in DutyType.values)
            type.code: {
              'name': type.name,
              'label': type.label,
              'color': type.color.toARGB32(),
              'onColor': type.onColor.toARGB32(),
            }
        },
        'rosters': cards,
      }));
  await HomeWidget.updateWidget(qualifiedAndroidName: _widgetClass);
}
