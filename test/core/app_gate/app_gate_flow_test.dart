import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/app_gate/data/lease_verifier_impl.dart';
import 'package:synapse/core/app_gate/domain/app_gate_repository.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/domain/install_source.dart';
import 'package:synapse/core/app_gate/domain/usecases/app_gate_usecases.dart';
import 'package:synapse/core/app_gate/domain/usecases/watch_app_gate.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/usecases/main_usecase.dart';

/// The fixed vector signed by the Edge Function's own code (supabase/functions/_shared/app_lease_test.ts) with a
/// public TEST seed (1..32), never the real key.
final Map<String, Object?> vector =
    jsonDecode(File('test/core/app_gate/fixtures/lease_vector.json').readAsStringSync())
        as Map<String, Object?>;
final String testKid = vector['kid']! as String;
final Map<String, String> testKeys = <String, String>{testKid: vector['public_key']! as String};
final String validRaw = jsonEncode(vector['lease']);
const String org = '00000000-0000-4000-8000-000000000001';
const String device = '00000000-0000-4000-8000-000000000002';

/// The vector's payload re-signed is impossible here: forged variants change bytes and keep the old signature.
String forged(Map<String, Object?> Function(Map<String, Object?> p) change) {
  final Map<String, Object?> lease = Map<String, Object?>.from(
    vector['lease']! as Map<String, Object?>,
  );
  final Map<String, Object?> p =
      jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(lease['payload']! as String))))
          as Map<String, Object?>;
  lease['payload'] = base64Url.encode(utf8.encode(jsonEncode(change(p)))).replaceAll('=', '');
  return jsonEncode(lease);
}

class _Store implements LicenceClockStore {
  ClockSnapshot snap = const ClockSnapshot();
  @override
  Future<ClockSnapshot> load() async => snap;
  @override
  Future<void> save(ClockSnapshot snapshot) async => snap = snapshot;
}

/// The PC's notes, kept across "restarts" (a new use case on the same repo).
class _Repo implements AppGateRepository {
  String? lease;
  BlockedBuild? blocked;
  final Map<String, String> marks = <String, String>{};
  String? next;
  final StreamController<Either<Failure, Unit>> changes =
      StreamController<Either<Failure, Unit>>.broadcast();

  @override
  Future<Either<Failure, String?>> readLease() async => Right<Failure, String?>(lease);
  @override
  Future<Either<Failure, Unit>> writeLease(String raw) async {
    lease = raw;
    return const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, BlockedBuild?>> readBlocked() async =>
      Right<Failure, BlockedBuild?>(blocked);
  @override
  Future<Either<Failure, Unit>> writeBlocked(BlockedBuild? b) async {
    blocked = b;
    return const Right<Failure, Unit>(unit);
  }

  @override
  Future<Either<Failure, String?>> readMark(String name) async =>
      Right<Failure, String?>(marks[name]);
  @override
  Future<Either<Failure, Unit>> writeMark(String name, String value) async {
    marks[name] = value;
    return const Right<Failure, Unit>(unit);
  }

  @override
  Stream<Either<Failure, Unit>> watchChanges() => changes.stream;

  @override
  Future<Either<Failure, String>> fetchLease({
    required String deviceId,
    required String version,
    required String platform,
    InstallEvidence install = InstallEvidence.unknown,
  }) async =>
      next == null ? const Left<Failure, String>(NotFoundFailure()) : Right<Failure, String>(next!);
}

void main() {
  final Ed25519LeaseVerifier verifier = Ed25519LeaseVerifier(keys: testKeys);

  group('verifier', () {
    test('the signed vector verifies and reads', () async {
      final AppLease? l = await verifier.verify(validRaw);
      expect(l, isNotNull);
      expect(l!.deviceId, device);
      expect(l.maxOfflineDays, 7);
      expect(l.validUntil, DateTime.utc(2026, 12, 13, 10));
      expect(l.minFor('windows', DateTime.utc(2026, 12, 21)), '2.4.0');
      expect(l.notesAr, 'إصلاحات');
    });

    test('a changed payload is refused', () async {
      expect(
        await verifier.verify(
          forged((Map<String, Object?> p) => p..['valid_until'] = '2099-01-01T00:00:00.000Z'),
        ),
        isNull,
      );
      expect(
        await verifier.verify(
          forged((Map<String, Object?> p) => p..['min_now'] = <String, String>{'default': '0.0.1'}),
        ),
        isNull,
      );
    });

    test('an unknown key id, a bad signature or junk is refused', () async {
      final Map<String, Object?> l = Map<String, Object?>.from(
        vector['lease']! as Map<String, Object?>,
      );
      expect(
        await verifier.verify(jsonEncode(<String, Object?>{...l, 'kid': 'ffffffffffffffff'})),
        isNull,
      );
      expect(await verifier.verify(jsonEncode(<String, Object?>{...l, 'sig': 'AAAA'})), isNull);
      expect(await verifier.verify('not json'), isNull);
      // The real key list does not accept the test key.
      expect(await Ed25519LeaseVerifier().verify(validRaw), isNull);
    });
  });

  group('watch', () {
    late _Repo repo;
    late DateTime pc;
    late TrustedClock clock;
    GateRegistration? reg;

    Future<GateState> state(String version, {GateRegistration? registration}) async {
      final WatchAppGateUsecase watch = WatchAppGateUsecase(
        repo: repo,
        verifier: verifier,
        clock: clock,
        registration: () => registration ?? reg,
        version: version,
        platform: 'windows',
        ticks: const Stream<Object?>.empty(),
        recheck: const Stream<Object?>.empty(),
      );
      final Either<Failure, GateState> first = await watch(params: const NoParams()).first;
      return first.getOrElse(() => throw StateError('no state'));
    }

    setUp(() async {
      repo = _Repo();
      pc = DateTime.utc(2026, 12, 7, 10);
      clock = TrustedClock(pcNow: () => pc, store: _Store());
      await clock.load();
      reg = (deviceId: device, orgId: org);
    });

    test('a valid lease for this PC opens it', () async {
      repo.lease = validRaw;
      expect((await state('2.4.0')).lock, GateLock.none);
    });

    test('a forged lease counts as none: locked until online', () async {
      repo.lease = forged(
        (Map<String, Object?> p) => p..['valid_until'] = '2099-01-01T00:00:00.000Z',
      );
      repo.marks[GateMarks.everLeased] = '1';
      expect((await state('2.4.0')).lock, GateLock.noLease);
    });

    test('a lease of another PC counts as none', () async {
      repo.lease = validRaw;
      repo.marks[GateMarks.everLeased] = '1';
      final GateState s = await state('2.4.0', registration: (deviceId: 'other', orgId: org));
      expect(s.lock, GateLock.noLease);
    });

    test('past valid_until it locks', () async {
      repo.lease = validRaw;
      pc = DateTime.utc(2026, 12, 13, 10);
      expect((await state('2.4.0')).lock, GateLock.offline);
    });

    test('the clock set back below the highest time seen locks', () async {
      repo.lease = validRaw;
      clock.now(); // seen 7 December
      pc = DateTime.utc(2026, 12, 7, 9);
      expect((await state('2.4.0')).lock, GateLock.clock);
    });

    test('version blocked persists across restarts and offline; a newer build clears it', () async {
      repo.lease = validRaw;
      pc = DateTime.utc(2026, 12, 21); // past enforce_from: minimum 2.4.0
      expect((await state('2.3.0')).lock, GateLock.version);
      expect(repo.blocked?.version, '2.3.0');
      // Restart with the lease gone (deleted, or never kept): still blocked.
      repo.lease = null;
      expect((await state('2.3.0')).lock, GateLock.version);
      // The newer build on the same PC lifts it.
      // (The test lease itself ran out on 13 December, so the PC now asks to connect: not a version lock.)
      repo.lease = validRaw;
      final GateState updated = await state('2.4.0');
      expect(updated.lock, GateLock.offline);
      expect(repo.blocked, isNull);
    });

    test('refresh keeps only a lease for this PC', () async {
      repo.next = validRaw;
      final RefreshAppLeaseUsecase refresh = RefreshAppLeaseUsecase(
        repo: repo,
        verifier: verifier,
        registration: () => reg,
        version: '2.4.0',
        platform: 'windows',
      );
      expect((await refresh(params: const NoParams())).isRight(), isTrue);
      expect(repo.lease, validRaw);
      repo.lease = null;
      reg = (deviceId: 'other', orgId: org);
      expect((await refresh(params: const NoParams())).isLeft(), isTrue);
      expect(repo.lease, isNull);
    });
  });
}
