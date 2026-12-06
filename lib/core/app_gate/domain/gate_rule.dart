import 'package:synapse/core/app_gate/domain/app_semver.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';

/// Everything the gate decides from, read at one moment.
class GateInputs {
  const GateInputs({
    required this.version,
    required this.platform,
    required this.registered,
    required this.now,
    required this.lease,
    required this.blocked,
    this.clockSetBack = false,
    this.runSinceContact = Duration.zero,
    this.legacyContact,
  });

  final String version;
  final String platform;

  /// This PC belongs to a clinic (a new install before its first sign-in is never locked: it needs the internet
  /// to sign in anyway).
  final bool registered;

  /// The trusted time (never below the highest time seen).
  final DateTime now;

  /// The last lease whose signature, PC and clinic were checked; null when none.
  final AppLease? lease;
  final BlockedBuild? blocked;

  /// The PC clock went back more than the tolerance below the highest time seen.
  final bool clockSetBack;

  /// The app's running time since the last server contact (no clock change moves it).
  final Duration runSinceContact;

  /// The last server contact of a build from before the lease (once, on the first start after updating).
  final DateTime? legacyContact;
}

/// The version gate and the offline lease, decided offline. Pure: one case table in the tests.
abstract final class GateRule {
  static const int noticeDays = 7;
  static const int redDays = 3;

  /// The offline period a build from before the lease had (30 days, the server's default), counted once from its
  /// last contact so updating offline does not lock a PC that was online recently.
  static const Duration legacyGrace = Duration(days: 30);

  static GateState evaluate(GateInputs i) {
    final AppLease? lease = i.lease;
    final DateTime now = i.now.toUtc();
    final bool updateAvailable =
        lease != null && AppSemver.compare(lease.latestVersion, i.version) > 0;
    final String? upcoming = lease?.upcomingFor(i.platform, now);
    final bool upcomingHits = upcoming != null && AppSemver.isBelow(i.version, upcoming);
    GateState make(
      GateLock lock, {
      String? required,
      DateTime? lockAt,
      int? daysLeft,
      OfflineLevel level = OfflineLevel.none,
    }) => GateState(
      version: i.version,
      platform: i.platform,
      lock: lock,
      requiredVersion: required,
      lockAt: lockAt,
      daysLeft: daysLeft,
      offlineLevel: level,
      updateAvailable: updateAvailable,
      upcomingMin: upcomingHits ? upcoming : null,
      upcomingAt: upcomingHits ? lease!.enforceFrom : null,
      lease: lease,
    );

    // 1. Version: the remembered block of this very build, or the lease's minimum.
    final BlockedBuild? b = i.blocked;
    if (b != null && (b.version == i.version || AppSemver.isBelow(i.version, b.required))) {
      return make(GateLock.version, required: b.required);
    }
    if (lease != null) {
      final String min = lease.minFor(i.platform, now);
      if (AppSemver.isBelow(i.version, min)) {
        return make(GateLock.version, required: min);
      }
    }
    if (lease != null && !lease.installAllowed) {
      return make(GateLock.install);
    }
    if (!i.registered) {
      return make(GateLock.none);
    }

    // 2. The offline period: the lease's end, or once the legacy grace.
    final DateTime? until = lease?.validUntil ?? i.legacyContact?.toUtc().add(legacyGrace);
    if (until == null) {
      return make(GateLock.noLease);
    }
    if (i.clockSetBack || (lease != null && now.isBefore(lease.issuedAt.subtract(_tolerance)))) {
      return make(GateLock.clock, lockAt: until);
    }
    final Duration maxRun = Duration(days: lease?.maxOfflineDays ?? legacyGrace.inDays);
    if (!now.isBefore(until) || i.runSinceContact >= maxRun) {
      return make(GateLock.offline, lockAt: until, daysLeft: 0, level: OfflineLevel.red);
    }
    final int left = daysLeft(now, until);
    final OfflineLevel level = left <= redDays
        ? OfflineLevel.red
        : left <= noticeDays
        ? OfflineLevel.notice
        : OfflineLevel.none;
    return make(GateLock.none, lockAt: until, daysLeft: left, level: level);
  }

  static const Duration _tolerance = Duration(minutes: 10);

  /// Whole days from [now] to [until], rounded down: 6 days and 23 hours is 6 (the panel turns red three full days
  /// ahead at the latest).
  static int daysLeft(DateTime now, DateTime until) {
    final Duration d = until.difference(now);
    return d.isNegative ? 0 : d.inDays;
  }

  /// Whether a remembered block is lifted: by a newer build at or above its minimum, or by a lease signed after it
  /// whose minimum this build meets (the owner lowered the minimum). The internet coming back alone never lifts it.
  static bool liftsBlock(
    BlockedBuild b, {
    required String version,
    AppLease? lease,
    required String platform,
    required DateTime now,
  }) {
    if (version != b.version && !AppSemver.isBelow(version, b.required)) {
      return true;
    }
    if (lease != null && lease.issuedAt.isAfter(b.at)) {
      return !AppSemver.isBelow(version, lease.minFor(platform, now));
    }
    return false;
  }
}
