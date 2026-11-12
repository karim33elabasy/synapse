@Tags(<String>['sync'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show SignOutScope;
import 'package:synapse/core/auth/data/device_remote.dart';
import 'package:synapse/core/auth/data/member_model.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/data/session_remote.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/power_sync_app_database.dart';
import 'package:synapse/core/db/schema.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/sync/data/server_time_service.dart';
import 'package:synapse/core/sync/data/synapse_connector.dart';
import 'package:synapse/core/sync/data/sync_credentials.dart';
import 'package:synapse/core/sync/data/sync_issues_store.dart';
import 'package:synapse/core/sync/data/upload_remote.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/numbering_service.dart';

import '../helpers/in_memory_secure_store.dart';

// Needs the dev Supabase project and PowerSync: see dart_test.yaml. Not part of a plain run.
const String _url = String.fromEnvironment('SUPABASE_URL');
const String _anon = String.fromEnvironment('SUPABASE_ANON_KEY');
const String _sync = String.fromEnvironment('POWERSYNC_URL');
const String _login = String.fromEnvironment('SYNC_TEST_LOGIN');
const String _password = String.fromEnvironment('SYNC_TEST_PASSWORD');

/// A second member of the same clinic (an Owner can add one in Settings > Staff), for the
/// shared-PC test. Optional: without it that test skips.
const String _login2 = String.fromEnvironment('SYNC_TEST_LOGIN2');
const String _password2 = String.fromEnvironment('SYNC_TEST_PASSWORD2');

final bool _ready = <String>[
  _url,
  _anon,
  _sync,
  _login,
  _password,
].every((String v) => v.isNotEmpty);

/// One simulated PC: its own encrypted-free database, member session, identity and connector.
class _Pc {
  _Pc._(this.name, this.dir, this.db, this.pool, this.identity, this.connector, this.numbering);

  final String name;
  final Directory dir;
  final PowerSyncAppDatabase db;
  final MemberSessionPool pool;
  final SessionIdentity identity;
  final SynapseConnector connector;
  final NumberingService numbering;

  static Future<_Pc> create(String name, String runId) async {
    final Directory dir = await Directory.systemTemp.createTemp('synapse_sync_${name}_');
    final SessionIdentity identity = SessionIdentity();
    final PowerSyncAppDatabase db = await PowerSyncAppDatabase.open(
      path: '${dir.path}/pc.db',
      schema: appSchema,
      identity: identity,
      clock: const SystemClockService(),
    );
    final MemberSessionPool pool = MemberSessionPool(
      secureStore: InMemorySecureStore(),
      supabaseUrl: _url,
      supabaseAnonKey: _anon,
    );
    final MemberModel member = await SupabaseSessionRemote(
      pool: pool,
    ).signIn(signInName: _login, password: _password);
    final SupabaseDeviceRemote devices = SupabaseDeviceRemote(pool: pool);
    final String branchId = (await devices.fetchBranches(memberId: member.id)).first.id;
    final RegisteredDevice device = await devices.registerDevice(
      memberId: member.id,
      branchId: branchId,
      name: 'SYNCTEST $name $runId',
      appVersion: 'test',
    );
    identity
      ..setRegistration(
        DeviceRegistrationEntity(
          orgId: device.orgId,
          branchId: branchId,
          branchCode: device.branchCode,
          deviceId: device.deviceId,
          deviceCode: device.code,
          deviceName: name,
          registeredAt: DateTime.now().toUtc(),
        ),
      )
      ..setMember(member.toCurrent());
    final SyncCredentials credentials = SyncCredentials(
      pool: pool,
      endpoint: _sync,
      candidateMemberIds: () async => <String>[member.id],
    );
    final SynapseConnector connector = SynapseConnector(
      credentials: credentials,
      remote: SupabaseUploadRemote(pool: pool),
      issues: SyncIssuesStore(db: db),
      serverTime: ServerTimeService(db: db),
      hasSession: (String id) => pool.clientFor(id) != null,
    );
    return _Pc._(
      name,
      dir,
      db,
      pool,
      identity,
      connector,
      NumberingService(db: db, identity: identity),
    );
  }

  Future<void> online() => db.powerSync.connect(connector: connector);

  Future<void> offline() => db.powerSync.disconnect();

  Future<String> register(String name, {String? area}) async {
    late String id;
    await db.writeTransaction((DbTransaction tx) async {
      final String code = await numbering.nextPatientCode(tx);
      id = await tx.insert(Tables.contacts, <String, Object?>{
        'code': code,
        'full_name': name,
        'phone_e164': '+2010${code.hashCode.abs() % 100000000}'.padRight(14, '0').substring(0, 14),
        'source': 'walk_in',
        'lifecycle': 'active',
        'first_branch_id': identity.branchId,
        'area': area,
        'search_text': name.toLowerCase(),
      });
      await tx.insertEvent(contactId: id, typeKey: 'contact_created');
    });
    return id;
  }

  Future<void> change(String id, Map<String, Object?> changes) async {
    await db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.contacts, id, changes);
    });
  }

  Future<List<DbRow>> patients(String runId) => db.getAll(
    "SELECT * FROM ${Tables.contacts} WHERE full_name LIKE ? ORDER BY code",
    <Object?>['SYNCTEST $runId%'],
  );

  Future<void> dispose() async {
    await db.powerSync.disconnect();
    await db.close();
    await pool.dispose();
    if (dir.existsSync()) {
      await dir.delete(recursive: true);
    }
  }
}

/// What each PC holds right now, printed when two PCs do not agree in time.
Future<String> _diagnose(List<_Pc> pcs, String runId) async {
  final StringBuffer out = StringBuffer();
  for (final _Pc pc in pcs) {
    final List<DbRow> queue = await pc.db.getAll('SELECT COUNT(*) AS n FROM ps_crud');
    final List<DbRow> issues = await pc.db.getAll(
      'SELECT kind, reason_code, server_code, status, attempts FROM sync_issues',
    );
    final List<DbRow> mine = await pc.patients(runId);
    out.writeln(
      '${pc.name}: ${mine.length} patients, ${queue.first['n']} queued, issues: '
      '${issues.map((DbRow r) => '${r['kind']}/${r['reason_code']}/${r['server_code']}/${r['status']}/${r['attempts']}').toList()}',
    );
  }
  return out.toString();
}

Future<void> _waitFor(
  Future<bool> Function() condition, {
  int seconds = 90,
  Future<String> Function()? diagnose,
}) async {
  final DateTime end = DateTime.now().add(Duration(seconds: seconds));
  while (DateTime.now().isBefore(end)) {
    if (await condition()) {
      return;
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
  }
  final String detail = diagnose == null ? '' : '\n${await diagnose()}';
  fail('waited ${seconds}s for the PCs to agree$detail');
}

void main() {
  final String baseId = DateTime.now().millisecondsSinceEpoch.toString();
  int testNumber = 0;
  // One id per test, so patients left by an earlier test are never counted by a later one.
  late String runId;
  late _Pc one;
  late _Pc two;

  // flutter_test replaces every HTTP request with an empty 400 answer. These tests talk to the
  // real servers, so the real HTTP client is put back.
  setUpAll(() {
    HttpOverrides.global = null;
    // The connector logs only decisions and codes (never data); show them here.
    Logger.root.level = Level.ALL;
    Logger.root.onRecord.listen((LogRecord r) {
      if (r.loggerName == 'synapse') {
        // ignore: avoid_print
        print('synapse: ${r.message}');
      }
    });
  });

  setUp(() async {
    runId = '$baseId-${testNumber++}';
    one = await _Pc.create('PC1', runId);
    two = await _Pc.create('PC2', runId);
    await one.online();
    await two.online();
  });

  tearDown(() async {
    await one.dispose();
    await two.dispose();
  });

  group(
    'one PC, two members (US3, SC-006)',
    skip: _ready && _login2.isNotEmpty ? false : 'needs a second member, see two_devices_test.dart',
    () {
      test('interleaved offline writes reach the server under their own authors', () async {
        final MemberModel second = await SupabaseSessionRemote(
          pool: one.pool,
        ).signIn(signInName: _login2, password: _password2);
        await one.offline();

        final String first = one.identity.member!.memberId;
        final String a = await one.register('SYNCTEST $runId by-first');
        one.identity.setMember(second.toCurrent());
        final String b = await one.register('SYNCTEST $runId by-second');
        await one.change(a, <String, Object?>{'area': 'edited by the second member'});

        await one.online();
        await _waitFor(() async => (await one.db.getAll('SELECT 1 FROM ps_crud')).isEmpty);
        final List<dynamic> rows = await one.pool
            .clientFor(first)!
            .from('contacts')
            .select('id, created_by, updated_by')
            .inFilter('id', <String>[a, b]);
        final Map<String, Map<String, dynamic>> byId = <String, Map<String, dynamic>>{
          for (final dynamic r in rows) (r as Map<String, dynamic>)['id'] as String: r,
        };
        expect(byId[a]!['created_by'], first, reason: 'registered by the first member');
        expect(byId[a]!['updated_by'], second.id, reason: 'corrected by the second member');
        expect(byId[b]!['created_by'], second.id);
      });

      test(
        'a member whose session ended has the change parked; the other member still arrives (FR-025)',
        () async {
          final MemberModel second = await SupabaseSessionRemote(
            pool: one.pool,
          ).signIn(signInName: _login2, password: _password2);
          await one.offline();

          final String first = one.identity.member!.memberId;
          final String ok = await one.register('SYNCTEST $runId by-first-ok');
          one.identity.setMember(second.toCurrent());
          final String refused = await one.register('SYNCTEST $runId by-second-refused');
          // The second member's session is ended on the server (as when an Owner disables them).
          await one.pool.clientFor(second.id)!.auth.signOut(scope: SignOutScope.global);

          await one.online();
          await _waitFor(() async => (await one.db.getAll('SELECT 1 FROM ps_crud')).isEmpty);
          final List<DbRow> issues = await one.db.getAll(
            "SELECT reason_code FROM sync_issues WHERE status = 'open'",
          );
          expect(issues, isNotEmpty, reason: 'the refused change is in Needs attention');
          expect(issues.first['reason_code'], 'member_session_ended');
          final List<dynamic> rows = await one.pool
              .clientFor(first)!
              .from('contacts')
              .select('id')
              .inFilter('id', <String>[ok, refused]);
          expect(rows.map((dynamic r) => (r as Map<String, dynamic>)['id']), <String>[ok]);
        },
      );
    },
  );

  group(
    'two PCs of one clinic (quickstart US4)',
    skip: _ready ? false : 'needs env, see dart_test.yaml',
    () {
      test('a patient registered on one online PC appears on the other within 5 seconds', () async {
        final Stopwatch sw = Stopwatch()..start();
        final String id = await one.register('SYNCTEST $runId online');
        await _waitFor(
          () async =>
              (await two.db.getOptional('SELECT 1 FROM contacts WHERE id = ?', <Object?>[id])) !=
              null,
          seconds: 30,
        );
        sw.stop();
        // ignore: avoid_print
        print('PC1 -> PC2: ${sw.elapsedMilliseconds} ms');
        expect(sw.elapsedMilliseconds, lessThan(5000), reason: 'SC-002 on a normal connection');
      });

      test(
        'both offline: each registers patients, one shared patient gets two different corrections',
        () async {
          final String x = await one.register('SYNCTEST $runId X');
          await _waitFor(
            () async =>
                (await two.db.getOptional('SELECT 1 FROM contacts WHERE id = ?', <Object?>[x])) !=
                null,
          );
          await two.register('SYNCTEST $runId Y');
          await _waitFor(
            () async =>
                (await one.patients(runId)).length == 2 && (await two.patients(runId)).length == 2,
          );

          await one.offline();
          await two.offline();
          await one.register('SYNCTEST $runId A1');
          await one.register('SYNCTEST $runId A2');
          await one.change(x, <String, Object?>{'phone2': '+201111111111'});
          await two.register('SYNCTEST $runId B1');
          await two.register('SYNCTEST $runId B2');
          await two.change(x, <String, Object?>{'area': 'Maadi'});

          await two.online();
          await one.online();
          await _waitFor(
            () async =>
                (await one.patients(runId)).length == 6 && (await two.patients(runId)).length == 6,
            diagnose: () => _diagnose(<_Pc>[one, two], runId),
          );

          for (final _Pc pc in <_Pc>[one, two]) {
            final List<DbRow> rows = await pc.patients(runId);
            expect(
              rows.map((DbRow r) => r['code']).toSet(),
              hasLength(6),
              reason: '${pc.name}: each patient once',
            );
            final DbRow shared = rows.firstWhere((DbRow r) => r['id'] == x);
            expect(shared['phone2'], '+201111111111', reason: '${pc.name}: the phone correction');
            expect(shared['area'], 'Maadi', reason: '${pc.name}: the area correction');
          }
          expect(await one.db.getAll('SELECT 1 FROM sync_issues'), isEmpty);
          expect(await two.db.getAll('SELECT 1 FROM sync_issues'), isEmpty);
        },
      );

      test(
        'the same field changed on both PCs while offline: the later edit wins on both, in either reconnect order',
        () async {
          final String x = await one.register('SYNCTEST $runId same-field');
          await _waitFor(
            () async =>
                (await two.db.getOptional('SELECT 1 FROM contacts WHERE id = ?', <Object?>[x])) !=
                null,
          );
          await one.offline();
          await two.offline();
          await one.change(x, <String, Object?>{'area': 'First edit'});
          await Future<void>.delayed(const Duration(milliseconds: 1500));
          await two.change(x, <String, Object?>{'area': 'Later edit'});

          // The PC with the older edit reconnects last, to prove arrival order does not decide.
          await two.online();
          await _waitFor(() async => (await two.db.getAll('SELECT 1 FROM ps_crud')).isEmpty);
          await one.online();
          await _waitFor(() async {
            final DbRow? a = await one.db.getOptional(
              'SELECT area FROM contacts WHERE id = ?',
              <Object?>[x],
            );
            final DbRow? b = await two.db.getOptional(
              'SELECT area FROM contacts WHERE id = ?',
              <Object?>[x],
            );
            return a?['area'] == 'Later edit' && b?['area'] == 'Later edit';
          });
        },
      );
    },
  );
}
