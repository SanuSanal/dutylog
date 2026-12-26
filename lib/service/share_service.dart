import 'package:anjus_duties/models/roster.dart';
import 'package:anjus_duties/service/duty_api.dart';
import 'package:anjus_duties/service/local_storage_service.dart';

/// Saves a roster opened from a link, replacing an older link to the same one.
Future<void> saveSharedRoster(Roster opened) async {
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
  await saveRosters(
      addSharedRoster(await loadRosters(), opened, ids: ids, revoked: revoked));
}
