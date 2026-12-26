import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';

/// Saves a roster opened from a link, replacing an older link to the same one.
/// Returns true if it is new and looks the same as a different saved roster.
Future<bool> saveSharedRoster(Roster opened) async {
  // Rosters saved by version 1.0.0 or while offline have no rosterId yet.
  final unidentified = (await loadRosters()).where((r) =>
      !r.isOwned &&
      r.rosterId == null &&
      r.name == opened.name &&
      !r.isSameAs(opened));

  final ids = <String, String>{};
  final revoked = <String>{};
  await Future.wait([
    for (final roster in [opened, ...unidentified])
      () async {
        final token = roster.shareToken!;
        try {
          final id = await DutyApi.instance.fetchSharedRosterId(token);
          if (id != null) ids[token] = id;
        } on ApiException catch (e) {
          if (e.isRevokedLink) revoked.add(token);
        }
      }()
  ]);

  // Read again, as the list may have changed while waiting.
  final saved = await loadRosters();
  final updated = addSharedRoster(saved, opened, ids: ids, revoked: revoked);
  await saveRosters(updated);

  final openedId = ids[opened.shareToken];
  if (updated.length == saved.length || openedId == null) return false;
  return updated.any((r) {
    final id = r.id ?? r.rosterId;
    return id != null && id != openedId && r.displayName == opened.name;
  });
}

Future<void> saveNickname(Roster roster, String nickname) async => saveRosters([
      for (final saved in await loadRosters())
        saved.isSameAs(roster) ? saved.withNickname(nickname) : saved
    ]);
