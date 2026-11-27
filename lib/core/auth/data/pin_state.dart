/// Which PIN hash this PC may check, from its own copy and the synced `members.pin_set_at`
/// (review D item 9: the hash itself never syncs; only its owner fetches it with `my_pin_hash`).
///
/// - No synced member row yet: the local copy is used as is.
/// - The server says "no PIN" (`pin_set_at` null) while this PC knew when its copy was set: the
///   PIN was reset, so there is none.
/// - The server's time differs from the local copy's (or the copy has none): the PIN changed on
///   another PC. The copy is [stale]: refresh it when online, and use it meanwhile.
class PinState {
  const PinState({required this.hash, required this.stale});

  factory PinState.resolve({
    required String? localHash,
    required String? localSetAt,
    required String? serverSetAt,
    required bool synced,
  }) {
    final String? hash = (localHash?.isNotEmpty ?? false) ? localHash : null;
    if (!synced) {
      return PinState(hash: hash, stale: false);
    }
    final DateTime? server = _parse(serverSetAt);
    final DateTime? local = _parse(localSetAt);
    if (server == null) {
      // Reset on the server (a copy this PC knew the time of), or never set.
      return PinState(hash: local != null ? null : hash, stale: false);
    }
    final bool stale = local == null || !local.isAtSameMomentAs(server);
    return PinState(hash: hash, stale: stale);
  }

  /// The hash to check a typed PIN against; null means "no PIN here".
  final String? hash;

  /// The server holds a newer PIN than [hash].
  final bool stale;

  /// Both PowerSync (`2026-11-27 10:00:00.123Z`) and PostgREST (`2026-11-27T10:00:00.123+00:00`)
  /// spellings of one instant compare equal.
  static DateTime? _parse(String? raw) =>
      raw == null || raw.isEmpty ? null : DateTime.tryParse(raw)?.toUtc();
}
