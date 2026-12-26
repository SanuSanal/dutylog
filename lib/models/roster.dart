/// A duty roster saved on this device: either the signed-in user's own
/// ([id] is set) or one opened from a view-only link ([shareToken] is set).
class Roster {
  final String name;
  final String? id;
  final String? shareToken;

  /// The server's id of a shared roster, or null if not known yet. It tells
  /// apart rosters of the same name, but gives no access.
  final String? rosterId;

  /// Chosen on this device for a shared roster. The owner never sees it.
  final String? nickname;
  final bool isHome;

  const Roster.owned(
      {required this.name, required String this.id, this.isHome = false})
      : shareToken = null,
        rosterId = null,
        nickname = null;

  const Roster.shared(
      {required this.name,
      required String this.shareToken,
      this.rosterId,
      this.nickname,
      this.isHome = false})
      : id = null;

  const Roster._(this.name, this.id, this.shareToken, this.rosterId,
      this.nickname, this.isHome);

  factory Roster.fromJson(Map<String, dynamic> json) => Roster._(
        json['name'] as String,
        json['id'] as String?,
        json['shareToken'] as String?,
        json['rosterId'] as String?,
        json['nickname'] as String?,
        json['isHome'] as bool? ?? false,
      );

  bool get isOwned => id != null;

  /// What to call the roster on screen. [name] is what its owner calls it.
  String get displayName => nickname ?? name;

  Roster withHome(bool isHome) =>
      Roster._(name, id, shareToken, rosterId, nickname, isHome);

  Roster withRosterId(String? rosterId) =>
      Roster._(name, id, shareToken, rosterId, nickname, isHome);

  /// An empty [nickname] brings back the original name.
  Roster withNickname(String? nickname) {
    final trimmed = nickname?.trim() ?? '';
    return Roster._(name, id, shareToken, rosterId,
        trimmed.isEmpty || trimmed == name ? null : trimmed, isHome);
  }

  bool isSameAs(Roster other) =>
      id == other.id && shareToken == other.shareToken;

  Map<String, dynamic> toJson() => {
        'name': name,
        'id': id,
        'shareToken': shareToken,
        'rosterId': rosterId,
        'nickname': nickname,
        'isHome': isHome,
      };
}

/// Replaces the owned rosters in [saved] with the server's list, keeping
/// shared rosters and the choice of home roster.
List<Roster> mergeOwnedRosters(List<Roster> saved, List<Roster> fromServer) {
  bool wasHome(Roster roster) =>
      saved.any((old) => old.isHome && old.isSameAs(roster));
  return [
    for (final roster in fromServer) roster.withHome(wasHome(roster)),
    ...saved.where((roster) => !roster.isOwned),
  ];
}

/// Adds a roster opened from a link, replacing any older link to the same one.
/// Owned rosters are never replaced.
///
/// [ids] are the roster ids of share tokens, and [revoked] the tokens that no
/// longer work. If it is unclear whether two links of the same name belong to
/// the same roster, both are kept.
List<Roster> addSharedRoster(List<Roster> saved, Roster opened,
    {Map<String, String> ids = const {}, Set<String> revoked = const {}}) {
  final openedId = ids[opened.shareToken];

  bool isReplaced(Roster old) {
    if (old.isOwned) return false;
    if (old.isSameAs(opened)) return true;
    if (openedId == null) return false;
    // A link that stopped working before its roster was known has most likely
    // been renewed.
    return old.rosterId == openedId ||
        old.rosterId == null &&
            old.name == opened.name &&
            revoked.contains(old.shareToken);
  }

  final rosters = [
    for (final roster in saved)
      roster.isOwned
          ? roster
          : roster.withRosterId(roster.rosterId ?? ids[roster.shareToken])
  ];
  final replaced = rosters.where(isReplaced).toList();
  if (replaced.isEmpty) return [...rosters, opened.withRosterId(openedId)];

  final updated = opened
      .withRosterId(openedId ?? replaced.first.rosterId)
      .withNickname(
          replaced.map((roster) => roster.nickname).nonNulls.firstOrNull)
      .withHome(replaced.any((roster) => roster.isHome));
  return [
    for (final roster in rosters)
      if (roster == replaced.first)
        updated
      else if (!replaced.contains(roster))
        roster
  ];
}
