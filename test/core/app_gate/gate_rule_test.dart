import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/app_gate/domain/app_semver.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/domain/gate_rule.dart';

final DateTime issued = DateTime.utc(2026, 12, 1, 10);

AppLease lease({
  int days = 30,
  Map<String, String> minNow = const <String, String>{'default': '2.3.0'},
  Map<String, String>? minNext,
  DateTime? enforceFrom,
  String latest = '2.4.0',
}) => AppLease(
  orgId: 'org',
  deviceId: 'dev',
  memberId: 'm',
  issuedAt: issued,
  validUntil: issued.add(Duration(days: days)),
  maxOfflineDays: days,
  minNow: minNow,
  minNext: minNext ?? minNow,
  enforceFrom: enforceFrom,
  latestVersion: latest,
  downloadBase: 'https://example.com/d',
);

GateState run({
  String version = '2.4.0',
  AppLease? l,
  DateTime? now,
  BlockedBuild? blocked,
  bool registered = true,
  bool setBack = false,
  Duration run = Duration.zero,
  DateTime? legacy,
}) => GateRule.evaluate(
  GateInputs(
    version: version,
    platform: 'windows',
    registered: registered,
    now: now ?? issued.add(const Duration(days: 1)),
    lease: l,
    blocked: blocked,
    clockSetBack: setBack,
    runSinceContact: run,
    legacyContact: legacy,
  ),
);

void main() {
  group('AppSemver', () {
    test('compares as numbers', () {
      expect(AppSemver.compare('2.10.0', '2.9.9'), 1);
      expect(AppSemver.compare('2.3.0', '2.3.0'), 0);
      expect(AppSemver.isBelow('2.2.9', '2.3.0'), isTrue);
      expect(AppSemver.isBelow('garbage', '0.0.1'), isTrue);
    });
  });

  group('version', () {
    test('a supported build is open', () => expect(run(l: lease()).lock, GateLock.none));

    test('a build below the minimum locks with the required version', () {
      final GateState s = run(version: '2.2.0', l: lease());
      expect(s.lock, GateLock.version);
      expect(s.requiredVersion, '2.3.0');
    });

    test('the per-platform minimum wins over the default', () {
      final GateState s = run(
        version: '2.3.5',
        l: lease(minNow: const <String, String>{'default': '2.3.0', 'windows': '2.4.0'}),
      );
      expect(s.lock, GateLock.version);
      expect(s.requiredVersion, '2.4.0');
    });

    test('an announced minimum warns until its date, then locks', () {
      final AppLease l = lease(
        minNext: const <String, String>{'default': '2.5.0'},
        enforceFrom: issued.add(const Duration(days: 5)),
      );
      final GateState before = run(l: l, now: issued.add(const Duration(days: 2)));
      expect(before.lock, GateLock.none);
      expect(before.upcomingMin, '2.5.0');
      expect(before.upcomingAt, issued.add(const Duration(days: 5)));
      final GateState after = run(l: l, now: issued.add(const Duration(days: 5)));
      expect(after.lock, GateLock.version);
      expect(after.requiredVersion, '2.5.0');
    });

    test('a remembered block holds with no lease, offline, and with an old lease', () {
      final BlockedBuild b = BlockedBuild(version: '2.4.0', required: '2.5.0', at: issued);
      expect(run(blocked: b).lock, GateLock.version);
      expect(run(blocked: b, l: lease()).lock, GateLock.version);
    });

    test('a newer build at the minimum lifts the block; the same build coming online does not', () {
      final BlockedBuild b = BlockedBuild(version: '2.4.0', required: '2.5.0', at: issued);
      final DateTime now = issued.add(const Duration(days: 1));
      expect(GateRule.liftsBlock(b, version: '2.5.0', platform: 'windows', now: now), isTrue);
      expect(GateRule.liftsBlock(b, version: '2.4.1', platform: 'windows', now: now), isFalse);
      // A new lease that still requires 2.5.0.
      final AppLease fresh = AppLease.fromJson(<String, Object?>{
        'org_id': 'org',
        'device_id': 'dev',
        'issued_at': now.toIso8601String(),
        'valid_until': now.add(const Duration(days: 30)).toIso8601String(),
        'min_now': <String, String>{'default': '2.5.0'},
        'min_next': <String, String>{'default': '2.5.0'},
        'latest': <String, String>{'version': '2.5.0'},
      })!;
      expect(
        GateRule.liftsBlock(b, version: '2.4.0', lease: fresh, platform: 'windows', now: now),
        isFalse,
      );
    });

    test(
      'only a lease signed after the block with a lower minimum lifts it (the owner lowered it)',
      () {
        final BlockedBuild b = BlockedBuild(version: '2.4.0', required: '2.5.0', at: issued);
        final DateTime now = issued.add(const Duration(days: 2));
        final AppLease lowered = AppLease.fromJson(<String, Object?>{
          'org_id': 'org',
          'device_id': 'dev',
          'issued_at': now.toIso8601String(),
          'valid_until': now.add(const Duration(days: 30)).toIso8601String(),
          'min_now': <String, String>{'default': '2.3.0'},
          'latest': <String, String>{'version': '2.5.0'},
        })!;
        expect(
          GateRule.liftsBlock(b, version: '2.4.0', lease: lowered, platform: 'windows', now: now),
          isTrue,
        );
        expect(
          GateRule.liftsBlock(b, version: '2.4.0', lease: lease(), platform: 'windows', now: now),
          isFalse,
          reason: 'the lease from before the block does not lift it',
        );
      },
    );
  });

  group('offline lease', () {
    test('a new install before sign-in is never locked', () {
      expect(run(registered: false).lock, GateLock.none);
    });

    test('a registered PC with no lease must connect', () => expect(run().lock, GateLock.noLease));

    test('the first start after updating uses the old contact once (30 days)', () {
      final DateTime contact = issued;
      expect(run(legacy: contact, now: contact.add(const Duration(days: 29))).lock, GateLock.none);
      expect(
        run(legacy: contact, now: contact.add(const Duration(days: 30))).lock,
        GateLock.offline,
      );
    });

    test('expired at valid_until', () {
      final AppLease l = lease(days: 7);
      expect(run(l: l, now: issued.add(const Duration(days: 7, minutes: -1))).lock, GateLock.none);
      final GateState s = run(l: l, now: issued.add(const Duration(days: 7)));
      expect(s.lock, GateLock.offline);
      expect(s.lockAt, issued.add(const Duration(days: 7)));
    });

    test('running time past the period locks even if the clock was held back', () {
      expect(run(l: lease(days: 7), run: const Duration(days: 7)).lock, GateLock.offline);
    });

    test('a clock set back locks until online', () {
      expect(run(l: lease(), setBack: true).lock, GateLock.clock);
    });

    test('a clock before the lease was signed locks', () {
      expect(run(l: lease(), now: issued.subtract(const Duration(hours: 1))).lock, GateLock.clock);
    });
  });

  group('countdown', () {
    test('more than 7 days: nothing', () {
      final GateState s = run(l: lease(), now: issued.add(const Duration(days: 22, hours: -1)));
      expect(s.daysLeft, 8);
      expect(s.offlineLevel, OfflineLevel.none);
    });

    test('7 days left: the daily notice', () {
      final GateState s = run(l: lease(), now: issued.add(const Duration(days: 23)));
      expect(s.daysLeft, 7);
      expect(s.offlineLevel, OfflineLevel.notice);
      expect(s.showOfflineNotice, isTrue);
      expect(s.copyWith(offlineNoticeHidden: true).showOfflineNotice, isFalse);
    });

    test('4 days left: still the notice; 3 days: the red panel', () {
      expect(
        run(l: lease(), now: issued.add(const Duration(days: 26))).offlineLevel,
        OfflineLevel.notice,
      );
      final GateState red = run(l: lease(), now: issued.add(const Duration(days: 27)));
      expect(red.offlineLevel, OfflineLevel.red);
      expect(red.showRedPanel, isTrue);
      expect(red.lockAt, issued.add(const Duration(days: 30)));
    });
  });

  group('update notice', () {
    test('shows for a newer release and hides when dismissed', () {
      final GateState s = run(
        version: '2.3.0',
        l: lease(latest: '2.4.0'),
      );
      expect(s.updateAvailable, isTrue);
      expect(s.showUpdateNotice, isTrue);
      expect(s.copyWith(updateNoticeHidden: true).showUpdateNotice, isFalse);
    });

    test('nothing when this is the latest', () {
      expect(
        run(
          version: '2.4.0',
          l: lease(latest: '2.4.0'),
        ).updateAvailable,
        isFalse,
      );
    });

    test('download links follow the release names', () {
      final AppLease l = lease(latest: '2.5.0');
      expect(
        l.fileUrl('windows', 'windows-x64-setup.exe'),
        'https://example.com/d/v2.5.0/SYNAPSE-2.5.0-windows-x64-setup.exe',
      );
      expect(l.sumsUrl, 'https://example.com/d/v2.5.0/SHA256SUMS.txt');
    });
  });
}
