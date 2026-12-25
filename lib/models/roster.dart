/// A duty roster saved on this device: either the signed-in user's own
/// ([id] is set) or one opened from a view-only link ([shareToken] is set).
class Roster {
  final String name;
  final String? id;
  final String? shareToken;
  final bool isHome;

  const Roster.owned(
      {required this.name, required String this.id, this.isHome = false})
      : shareToken = null;

  const Roster.shared(
      {required this.name,
      required String this.shareToken,
      this.isHome = false})
      : id = null;

  const Roster._(this.name, this.id, this.shareToken, this.isHome);

  factory Roster.fromJson(Map<String, dynamic> json) => Roster._(
        json['name'] as String,
        json['id'] as String?,
        json['shareToken'] as String?,
        json['isHome'] as bool? ?? false,
      );

  bool get isOwned => id != null;

  Roster withHome(bool isHome) => Roster._(name, id, shareToken, isHome);

  bool isSameAs(Roster other) =>
      id == other.id && shareToken == other.shareToken;

  Map<String, dynamic> toJson() =>
      {'name': name, 'id': id, 'shareToken': shareToken, 'isHome': isHome};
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

/// Adds a roster opened from a link. A newer link for the same name replaces
/// the old one, which may have been revoked. Owned rosters are never replaced.
List<Roster> addSharedRoster(List<Roster> saved, Roster shared) {
  final index = saved.indexWhere((r) => !r.isOwned && r.name == shared.name);
  if (index == -1) return [...saved, shared];
  return [...saved]..[index] = shared.withHome(saved[index].isHome);
}
