import 'package:equatable/equatable.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';

/// Why every window of the app is locked.
enum GateLock {
  /// Not locked.
  none,

  /// This build is below the minimum the owner set. Only an update unlocks it.
  version,

  /// The PC has not reached the server within the allowed offline period.
  offline,

  /// The PC's date and time were set back: the offline period cannot be trusted until it connects.
  clock,

  /// A registered PC holds no valid signed lease (never received, or forged): it must connect once.
  noLease,

  /// Store-only is on for this platform and this copy is not the store's (migration 20270512010100). Not
  /// remembered: switching store-only off unlocks at the next connection.
  install,
}

/// How close the offline lock is.
enum OfflineLevel {
  none,

  /// At most [GateRule.noticeDays] days left: a daily notice.
  notice,

  /// At most [GateRule.redDays] days left: a red panel in every window.
  red,
}

/// A build that was found below the minimum, remembered on this PC so restarting, staying offline or the internet
/// coming back never unlocks it. Keyed to the blocked build's version.
class BlockedBuild extends Equatable {
  const BlockedBuild({required this.version, required this.required, required this.at});

  final String version;
  final String required;

  /// Trusted time it was noted.
  final DateTime at;

  @override
  List<Object?> get props => <Object?>[version, required, at];
}

/// What the gate decided, for every window.
class GateState extends Equatable {
  const GateState({
    required this.version,
    required this.platform,
    this.lock = GateLock.none,
    this.requiredVersion,
    this.lockAt,
    this.daysLeft,
    this.offlineLevel = OfflineLevel.none,
    this.updateAvailable = false,
    this.upcomingMin,
    this.upcomingAt,
    this.lease,
    this.updateNoticeHidden = false,
    this.offlineNoticeHidden = false,
    this.today = '',
  });

  /// This build's version and platform.
  final String version;
  final String platform;
  final GateLock lock;

  /// The minimum this build is below ([GateLock.version]).
  final String? requiredVersion;

  /// When the offline lock starts (the lease's end), or null without a lease.
  final DateTime? lockAt;

  /// Whole days left before [lockAt], rounded up (0 on the last day).
  final int? daysLeft;
  final OfflineLevel offlineLevel;

  /// A newer version than this build is released.
  final bool updateAvailable;

  /// A minimum announced for later that this build is below, and from when.
  final String? upcomingMin;
  final DateTime? upcomingAt;

  /// The lease the decision came from (download links, notes).
  final AppLease? lease;

  /// The update notice was dismissed for this version today.
  final bool updateNoticeHidden;

  /// The offline notice was dismissed today.
  final bool offlineNoticeHidden;

  /// The local date of the decision (`yyyy-mm-dd`), the key of a dismissal.
  final String today;

  bool get locked => lock != GateLock.none;

  /// The update notice shows (not while locked: the lock screen offers the update itself).
  bool get showUpdateNotice => updateAvailable && !updateNoticeHidden && !locked;

  /// The daily offline notice shows (7 to 4 days left); from 3 days the red panel replaces it.
  bool get showOfflineNotice =>
      offlineLevel == OfflineLevel.notice && !offlineNoticeHidden && !locked;

  /// The red panel shows in every window, never dismissed.
  bool get showRedPanel => offlineLevel == OfflineLevel.red && !locked;

  GateState copyWith({bool? updateNoticeHidden, bool? offlineNoticeHidden, String? today}) =>
      GateState(
        version: version,
        platform: platform,
        lock: lock,
        requiredVersion: requiredVersion,
        lockAt: lockAt,
        daysLeft: daysLeft,
        offlineLevel: offlineLevel,
        updateAvailable: updateAvailable,
        upcomingMin: upcomingMin,
        upcomingAt: upcomingAt,
        lease: lease,
        updateNoticeHidden: updateNoticeHidden ?? this.updateNoticeHidden,
        offlineNoticeHidden: offlineNoticeHidden ?? this.offlineNoticeHidden,
        today: today ?? this.today,
      );

  @override
  List<Object?> get props => <Object?>[
    version,
    platform,
    lock,
    requiredVersion,
    lockAt,
    daysLeft,
    offlineLevel,
    updateAvailable,
    upcomingMin,
    upcomingAt,
    lease,
    updateNoticeHidden,
    offlineNoticeHidden,
    today,
  ];
}
