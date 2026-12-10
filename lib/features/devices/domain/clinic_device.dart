import 'package:equatable/equatable.dart';

/// How a PC left the clinic (review D item 19).
enum RevokeMode {
  /// Lost or stolen: cut off at once; its unsent work is lost.
  stolen('stolen'),

  /// Being replaced: may send its waiting work for 24 hours, then it is cut off.
  replaced('replaced');

  const RevokeMode(this.value);

  final String value;

  static RevokeMode? fromValue(String? v) {
    for (final RevokeMode m in RevokeMode.values) {
      if (m.value == v) {
        return m;
      }
    }
    return null;
  }
}

/// One PC of the clinic as Settings › Devices shows it (from `list_devices`, online).
class ClinicDevice extends Equatable {
  const ClinicDevice({
    required this.id,
    required this.name,
    required this.code,
    this.branchName,
    this.os,
    this.osVersion,
    this.appVersion,
    this.lastSeenAt,
    this.lastMemberName,
    this.retiredAt,
    this.revokeMode,
    this.revokeCutAt,
    this.wipedAt,
    this.clockSkewMs,
    this.members = const <String>[],
  });

  factory ClinicDevice.fromJson(Map<String, dynamic> j) {
    DateTime? at(String k) => DateTime.tryParse((j[k] as String?) ?? '')?.toUtc();
    return ClinicDevice(
      id: j['id'] as String,
      name: (j['name'] as String?) ?? '',
      code: (j['code'] as String?) ?? '',
      branchName: j['branch_name'] as String?,
      os: j['os'] as String?,
      osVersion: j['os_version'] as String?,
      appVersion: j['app_version'] as String?,
      lastSeenAt: at('last_seen_at'),
      lastMemberName: j['last_member_name'] as String?,
      retiredAt: at('retired_at'),
      revokeMode: RevokeMode.fromValue(j['revoke_mode'] as String?),
      revokeCutAt: at('revoke_cut_at'),
      wipedAt: at('wiped_at'),
      clockSkewMs: (j['clock_skew_ms'] as num?)?.toInt(),
      members: <String>[
        for (final Object? m in (j['members'] as List<dynamic>?) ?? const <Object?>[])
          if (m is Map && m['name'] is String) m['name'] as String,
      ],
    );
  }

  final String id;
  final String name;
  final String code;
  final String? branchName;
  final String? os;
  final String? osVersion;
  final String? appVersion;
  final DateTime? lastSeenAt;
  final String? lastMemberName;
  final DateTime? retiredAt;
  final RevokeMode? revokeMode;
  final DateTime? revokeCutAt;
  final DateTime? wipedAt;
  final int? clockSkewMs;

  /// People signed in on it now.
  final List<String> members;

  bool get removed => retiredAt != null;

  /// Removed but still sending its waiting work (a replaced PC before its cut time).
  bool leavingAt(DateTime now) =>
      removed && wipedAt == null && (revokeCutAt?.isAfter(now) ?? false);

  /// Seen in the last five minutes.
  bool onlineAt(DateTime now) =>
      !removed && lastSeenAt != null && now.difference(lastSeenAt!) < const Duration(minutes: 5);

  /// Not seen for more than [staleAfterDays] days, or running a build far behind the newest one in
  /// the clinic ([newest], e.g. `2.5.0`): a dead test PC or a forgotten one that still holds data.
  bool staleAt(DateTime now, {String? newest}) {
    if (removed) {
      return false;
    }
    final DateTime? seen = lastSeenAt;
    if (seen != null && now.difference(seen) > const Duration(days: staleAfterDays)) {
      return true;
    }
    return versionFarBehind(appVersion, newest);
  }

  static const int staleAfterDays = 14;

  /// Whole days since the PC was last seen, or null when it never was.
  int? daysSinceSeen(DateTime now) =>
      lastSeenAt == null ? null : now.difference(lastSeenAt!).inDays;

  /// True when [version] is a major behind [newest], or two or more minor versions behind.
  static bool versionFarBehind(String? version, String? newest) {
    final List<int>? a = _parts(version);
    final List<int>? b = _parts(newest);
    if (a == null || b == null) {
      return false;
    }
    return b[0] > a[0] || (b[0] == a[0] && b[1] - a[1] >= 2);
  }

  /// The highest `major.minor` among [versions] (as `major.minor.0`), or null.
  static String? newestOf(Iterable<String?> versions) {
    List<int>? best;
    for (final String? v in versions) {
      final List<int>? p = _parts(v);
      if (p != null && (best == null || p[0] > best[0] || (p[0] == best[0] && p[1] > best[1]))) {
        best = p;
      }
    }
    return best == null ? null : '${best[0]}.${best[1]}.0';
  }

  static List<int>? _parts(String? v) {
    final RegExpMatch? m = RegExp(r'^(\d+)\.(\d+)').firstMatch((v ?? '').trim());
    return m == null ? null : <int>[int.parse(m[1]!), int.parse(m[2]!)];
  }

  /// Whole minutes the PC clock was off at its last check, or null within the 5-minute limit.
  int? get clockOffMinutes {
    final int? s = clockSkewMs;
    if (s == null || s.abs() <= const Duration(minutes: 5).inMilliseconds) {
      return null;
    }
    return (s.abs() / 60000).round();
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    code,
    branchName,
    os,
    osVersion,
    appVersion,
    lastSeenAt,
    lastMemberName,
    retiredAt,
    revokeMode,
    revokeCutAt,
    wipedAt,
    clockSkewMs,
    members,
  ];
}
