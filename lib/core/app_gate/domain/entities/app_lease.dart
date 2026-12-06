import 'package:equatable/equatable.dart';
import 'package:synapse/core/app_gate/domain/app_semver.dart';

/// What the server signed on the last connection (Edge Function `app-lease`). Only ever built from a payload whose
/// Ed25519 signature was checked first ([LeaseVerifier]).
class AppLease extends Equatable {
  const AppLease({
    required this.orgId,
    required this.deviceId,
    required this.memberId,
    required this.issuedAt,
    required this.validUntil,
    required this.maxOfflineDays,
    required this.minNow,
    required this.minNext,
    required this.enforceFrom,
    required this.latestVersion,
    this.notesEn = '',
    this.notesAr = '',
    this.downloadBase = '',
    this.downloadPage = '',
    this.downloads = const <String, String>{},
    this.installSource = 'unknown',
    this.installAllowed = true,
    this.storeUrl,
    this.playIntegrity = false,
  });

  final String orgId;
  final String deviceId;
  final String memberId;

  /// Server time when it was signed.
  final DateTime issuedAt;

  /// [issuedAt] plus [maxOfflineDays]: the PC locks from then until it connects again.
  final DateTime validUntil;
  final int maxOfflineDays;

  /// The minimum per platform (and `default`) in force when it was signed.
  final Map<String, String> minNow;

  /// The minimum per platform from [enforceFrom] on (equal to [minNow] when nothing is announced).
  final Map<String, String> minNext;
  final DateTime? enforceFrom;
  final String latestVersion;
  final String notesEn;
  final String notesAr;
  final String downloadBase;
  final String downloadPage;

  /// Full-URL overrides per platform, set in the console.
  final Map<String, String> downloads;

  /// Where the server decided this PC's app came from (migration 20270512010100): store, direct, sideload, unknown.
  final String installSource;

  /// False when store-only is on for this platform and the app is not the store's: every window locks.
  final bool installAllowed;

  /// The store page of this platform (null when the console has none).
  final String? storeUrl;

  /// The server wants a Play Integrity token with the next lease request (Android).
  final bool playIntegrity;

  bool get fromStore => installSource == 'store';

  static String _pick(Map<String, String> map, String platform) {
    final String? own = map[platform];
    if (own != null && own.isNotEmpty) {
      return own;
    }
    return map['default'] ?? '0.0.0';
  }

  /// The minimum for [platform] at [at]: the announced one once [enforceFrom] has passed.
  String minFor(String platform, DateTime at) {
    final DateTime? from = enforceFrom;
    if (from != null && at.isBefore(from)) {
      return _pick(minNow, platform);
    }
    return _pick(minNext, platform);
  }

  /// The announced minimum for [platform] while it is still ahead (null when nothing is announced).
  String? upcomingFor(String platform, DateTime at) {
    final DateTime? from = enforceFrom;
    if (from == null || !at.isBefore(from)) {
      return null;
    }
    final String next = _pick(minNext, platform);
    return AppSemver.compare(next, _pick(minNow, platform)) > 0 ? next : null;
  }

  /// Where the latest build for [platform] is: the console's own link, else
  /// `<base>/v<ver>/SYNAPSE-<ver>-<suffix>` (the Release workflow's file names).
  String fileUrl(String platform, String suffix) {
    final String? own = downloads[platform];
    if (own != null && own.isNotEmpty) {
      return own;
    }
    return '$downloadBase/v$latestVersion/SYNAPSE-$latestVersion-$suffix';
  }

  /// The release's checksums (`SHA256SUMS.txt`, made by the Release workflow).
  String get sumsUrl => '$downloadBase/v$latestVersion/SHA256SUMS.txt';

  /// Reads the signed payload; null when a required part is missing or malformed.
  static AppLease? fromJson(Object? raw) {
    if (raw is! Map) {
      return null;
    }
    final Map<String, Object?> j = raw.cast<String, Object?>();
    final DateTime? issued = DateTime.tryParse('${j['issued_at'] ?? ''}');
    final DateTime? until = DateTime.tryParse('${j['valid_until'] ?? ''}');
    final Object? org = j['org_id'];
    final Object? device = j['device_id'];
    final Object? latest = j['latest'];
    if (issued == null || until == null || org is! String || device is! String) {
      return null;
    }
    final Map<String, Object?> l = latest is Map
        ? latest.cast<String, Object?>()
        : <String, Object?>{};
    final Object? inst = j['install'];
    final Map<String, Object?> install = inst is Map
        ? inst.cast<String, Object?>()
        : <String, Object?>{};
    final Object? store = install['store_url'];
    final Object? days = j['max_offline_days'];
    final String? from = j['enforce_from'] is String ? j['enforce_from']! as String : null;
    return AppLease(
      orgId: org,
      deviceId: device,
      memberId: '${j['member_id'] ?? ''}',
      issuedAt: issued.toUtc(),
      validUntil: until.toUtc(),
      maxOfflineDays: days is num ? days.toInt() : 30,
      minNow: _map(j['min_now']),
      minNext: _map(j['min_next']),
      enforceFrom: from == null ? null : DateTime.tryParse(from)?.toUtc(),
      latestVersion: AppSemver.isValid('${l['version']}') ? '${l['version']}' : '0.0.0',
      notesEn: '${l['notes_en'] ?? ''}',
      notesAr: '${l['notes_ar'] ?? ''}',
      downloadBase: '${j['download_base'] ?? ''}',
      downloadPage: '${j['download_page'] ?? ''}',
      downloads: _map(j['downloads']),
      installSource: install['source'] is String ? install['source']! as String : 'unknown',
      installAllowed: install['allowed'] != false,
      storeUrl: store is String && store.startsWith('https://') ? store : null,
      playIntegrity: install['play_integrity'] == true,
    );
  }

  static Map<String, String> _map(Object? raw) {
    if (raw is! Map) {
      return const <String, String>{};
    }
    return <String, String>{
      for (final MapEntry<Object?, Object?> e in raw.entries)
        if (e.key is String && e.value is String) e.key! as String: e.value! as String,
    };
  }

  @override
  List<Object?> get props => <Object?>[
    orgId,
    deviceId,
    memberId,
    issuedAt,
    validUntil,
    maxOfflineDays,
    minNow,
    minNext,
    enforceFrom,
    latestVersion,
    notesEn,
    notesAr,
    downloadBase,
    downloadPage,
    downloads,
    installSource,
    installAllowed,
    storeUrl,
    playIntegrity,
  ];
}
