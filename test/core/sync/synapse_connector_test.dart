import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:powersync/powersync.dart' show CrudTransaction;
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, PostgrestException;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/lead_growth.dart';
import 'package:synapse/core/db/power_sync_app_database.dart';
import 'package:synapse/core/db/schema.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/sync/data/server_time_service.dart';
import 'package:synapse/core/sync/data/synapse_connector.dart';
import 'package:synapse/core/sync/data/sync_credentials.dart';
import 'package:synapse/core/sync/data/sync_issues_store.dart';
import 'package:synapse/core/sync/data/upload_classifier.dart';
import 'package:synapse/core/sync/data/upload_remote.dart';
import 'package:synapse/features/patients/data/datasources/local_leads_datasource.dart';

import '../../helpers/fake_clock.dart';
import '../../helpers/in_memory_secure_store.dart';
import '../../helpers/test_database.dart';

class _Call {
  _Call(this.kind, this.memberId, this.table, this.id, this.data, this.deviceTime);

  final String kind;
  final String memberId;
  final String table;
  final String id;
  final Map<String, dynamic> data;
  final DateTime? deviceTime;
}

class _Remote implements UploadRemote {
  @override
  Future<void> savePaymentSchedule({
    required String memberId,
    required Map<String, dynamic> row,
  }) async {}

  @override
  Future<void> recordVendorBill({
    required String memberId,
    required Map<String, dynamic> row,
  }) async {
    final _Call c = _Call(
      'record_vendor_bill',
      memberId,
      'vendor_bills',
      '${row['id']}',
      row,
      null,
    );
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> recordExpense({required String memberId, required Map<String, dynamic> row}) async {
    final _Call c = _Call('record_expense', memberId, 'expenses', '${row['id']}', row, null);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> recordDoctorMoney({
    required String memberId,
    required Map<String, dynamic> row,
  }) async {
    final _Call c = _Call(
      'record_doctor_money',
      memberId,
      Tables.doctorMoney,
      '${row['id']}',
      row,
      null,
    );
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> recordSecurityEvent({
    required String memberId,
    required Map<String, dynamic> row,
  }) async {
    final _Call c = _Call('SECURITY', memberId, Tables.securityEvents, '${row['id']}', row, null);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> carryMoneyRow({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  }) async {
    final _Call c = _Call('CARRY', memberId, table, '${row['id']}', row, null);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> recordDoctorEarnings({
    required String memberId,
    required List<Map<String, dynamic>> rows,
  }) async {
    final _Call c = _Call(
      'record_doctor_earnings',
      memberId,
      Tables.doctorEarnings,
      rows.map((Map<String, dynamic> r) => r['id']).join(','),
      <String, dynamic>{'rows': rows},
      null,
    );
    _maybeFail(c);
    calls.add(c);
  }

  final List<_Call> calls = <_Call>[];

  /// Throw this for a call that matches [failWhen].
  Object? error;
  bool Function(_Call call)? failWhen;
  DateTime serverClock = DateTime.utc(2026, 11, 12, 12);

  void _maybeFail(_Call c) {
    if (error != null && (failWhen == null || failWhen!(c))) {
      throw error!;
    }
  }

  @override
  Future<DateTime?> mergeRow({
    required String memberId,
    required String table,
    required String id,
    required String op,
    required Map<String, dynamic> data,
    required DateTime deviceTime,
  }) async {
    final _Call c = _Call(op, memberId, table, id, data, deviceTime);
    _maybeFail(c);
    calls.add(c);
    return serverClock;
  }

  @override
  Future<DateTime?> mergeContact({
    required String memberId,
    required String id,
    required String op,
    required Map<String, dynamic> data,
    required DateTime deviceTime,
  }) async {
    final _Call c = _Call(op, memberId, Tables.contacts, id, data, deviceTime);
    _maybeFail(c);
    calls.add(c);
    return serverClock;
  }

  @override
  Future<void> mergeContacts({
    required String memberId,
    required String id,
    required String survivorId,
    required String mergedId,
    required Map<String, dynamic> choices,
    required String reason,
    required DateTime deviceTime,
  }) async {
    final _Call c = _Call('MERGE', memberId, Tables.contactMerges, id, <String, dynamic>{
      'survivor_id': survivorId,
      'merged_id': mergedId,
      'choices': choices,
      'reason': reason,
    }, deviceTime);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> insertIgnoringDuplicates({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  }) async {
    final _Call c = _Call('INSERT', memberId, table, row['id'] as String, row, null);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> recordMoney({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  }) async {
    final _Call c = _Call('MONEY', memberId, table, row['id'] as String, row, null);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> tagContact({
    required String memberId,
    required String contactId,
    required String tagId,
    String? expiresAt,
  }) async {
    final _Call c = _Call(
      'tag_contact',
      memberId,
      Tables.contactTags,
      '$contactId|$tagId',
      <String, dynamic>{'expires_at': expiresAt},
      null,
    );
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> untagContactRow({required String memberId, required String id}) async {
    final _Call c = _Call(
      'untag_contact_row',
      memberId,
      Tables.contactTags,
      id,
      const <String, dynamic>{},
      null,
    );
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> linkLead({
    required String memberId,
    required String leadId,
    required String patientId,
  }) async {
    final _Call c = _Call('link_lead', memberId, Tables.leadLinks, leadId, <String, dynamic>{
      'patient_id': patientId,
    }, null);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> recordManualMessage({
    required String memberId,
    required String id,
    required String contactId,
    required String text,
  }) async {
    final _Call c = _Call('record_manual_message', memberId, Tables.messages, id, <String, dynamic>{
      'contact_id': contactId,
      'text': text,
    }, null);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<void> markManualMessage({
    required String memberId,
    required String id,
    required String outcome,
  }) async {
    final _Call c = _Call('mark_manual_message', memberId, Tables.messages, id, <String, dynamic>{
      'outcome': outcome,
    }, null);
    _maybeFail(c);
    calls.add(c);
  }

  @override
  Future<DateTime?> serverNow({
    required String memberId,
    required String deviceId,
    required String appVersion,
  }) async => serverClock;

  @override
  Future<({DateTime? now, String status})> deviceHeartbeat({
    required String memberId,
    required String deviceId,
    required String appVersion,
    required String os,
    required String osVersion,
    required DateTime pcTime,
  }) async => (now: null, status: 'unknown');
}

CurrentMember _member(String id) => CurrentMember(
  memberId: id,
  displayName: id,
  roleKey: RoleKey.receptionist,
  permissions: const <Permission>{Permission.patientsCreate, Permission.patientsEdit},
);

void main() {
  late TestDatabase base;
  late SessionIdentity identity;
  late PowerSyncAppDatabase db;
  late FakeClockService clock;
  late _Remote remote;
  late Set<String> sessions;
  late SynapseConnector connector;
  late SyncIssuesStore issues;
  late ServerTimeService serverTime;

  setUp(() async {
    base = await TestDatabase.open();
    clock = FakeClockService(DateTime.utc(2026, 11, 12, 9));
    identity = SessionIdentity()
      ..setRegistration(
        DeviceRegistrationEntity(
          orgId: 'org-1',
          branchId: 'branch-1',
          branchCode: 'MN',
          deviceId: 'device-1',
          deviceCode: 'A',
          deviceName: 'R1',
          registeredAt: DateTime.utc(2026, 11, 12),
        ),
      );
    db = await PowerSyncAppDatabase.open(
      path: '${base.dir.path}/sync.db',
      schema: appSchema,
      identity: identity,
      clock: clock,
    );
    remote = _Remote();
    sessions = <String>{'mona', 'hala'};
    issues = SyncIssuesStore(db: db);
    serverTime = ServerTimeService(db: db);
    connector = SynapseConnector(
      credentials: SyncCredentials(
        pool: MemberSessionPool(
          secureStore: InMemorySecureStore(),
          supabaseUrl: 'u',
          supabaseAnonKey: 'k',
        ),
        endpoint: 'https://example.invalid',
        candidateMemberIds: () async => const <String>[],
      ),
      remote: remote,
      issues: issues,
      serverTime: serverTime,
      hasSession: (String id) => sessions.contains(id),
    );
  });

  tearDown(() async {
    await db.close();
    await base.dispose();
  });

  Future<void> writePatient(
    String member,
    String id,
    String name, {
    String code = 'MN-A-000001',
  }) async {
    identity.setMember(_member(member));
    await db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.contacts, <String, Object?>{
        'id': id,
        'code': code,
        'full_name': name,
        'phone_e164': '+201012345678',
      });
      await tx.insertEvent(contactId: id, typeKey: 'contact_created');
    });
  }

  Future<CrudTransaction?> next() => db.powerSync.getNextCrudTransaction();

  Future<int> queued() async => (await db.getAll('SELECT 1 FROM ps_crud')).length;

  test(
    'a catalog change goes through merge_row with JSON decoded and booleans as booleans',
    () async {
      identity.setMember(_member('hala'));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.departments, <String, Object?>{
          'name': 'Orthodontics',
          'name_i18n': '{"ar":"تقويم"}',
          'color_index': 3,
          'is_active': 1,
        });
      });
      await connector.uploadTransaction((await next())!);

      final _Call call = remote.calls.single;
      expect(call.table, Tables.departments);
      expect(call.kind, 'PUT');
      expect(call.data['name_i18n'], <String, Object?>{'ar': 'تقويم'});
      expect(call.data['is_active'], isTrue);
      expect(call.data['color_index'], 3);
      expect(await queued(), 0);
    },
  );

  test(
    'doctor pay: a plan goes to merge_row, a money row to record_doctor_money, and the earnings of '
    'one payment go together to record_doctor_earnings',
    () async {
      identity.setMember(_member('hala'));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.doctorPayPlans, <String, Object?>{
          'id': 'plan-1',
          'doctor_id': 'd1',
          'valid_from': '2026-11-01',
          'deduct_external': 1,
          'show_statement': 0,
        });
      });
      await connector.uploadTransaction((await next())!);
      final _Call plan = remote.calls.single;
      expect(plan.table, Tables.doctorPayPlans);
      expect(plan.data['deduct_external'], isTrue);
      expect(plan.data['show_statement'], isFalse);
      remote.calls.clear();

      await db.writeTransaction((DbTransaction tx) async {
        for (final (String id, String source) in <(String, String)>[
          ('e1', 'pay-1'),
          ('e2', 'pay-2'),
          ('e3', 'pay-1'),
        ]) {
          await tx.insert(Tables.doctorEarnings, <String, Object?>{
            'id': id,
            'doctor_id': 'd1',
            'source': 'payment',
            'source_id': source,
            'share_minor': 100,
          });
        }
        await tx.insert(Tables.doctorMoney, <String, Object?>{
          'id': 'm1',
          'doctor_id': 'd1',
          'kind': 'payout',
          'amount_minor': 145000,
          'withholding_minor': 7250,
        });
      });
      await connector.uploadTransaction((await next())!);
      expect(remote.calls.map((_Call c) => c.kind), <String>[
        'record_doctor_earnings',
        'record_doctor_earnings',
        'record_doctor_money',
      ]);
      expect(remote.calls[0].id, 'e1,e3');
      expect(remote.calls[1].id, 'e2');
      expect(remote.calls[2].data['amount_minor'], 145000);
      expect(await queued(), 0);
    },
  );

  test('a delete of a catalog row is never sent: it is parked', () async {
    identity.setMember(_member('hala'));
    await db.writeTransaction((DbTransaction tx) async {
      await tx.insert(Tables.departments, <String, Object?>{'name': 'Tmp dept'});
    });
    await connector.uploadTransaction((await next())!);
    expect(remote.calls, hasLength(1));
    remote.calls.clear();
    final List<DbRow> rows = await db.getAll('SELECT id FROM departments LIMIT 1');
    await db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal('DELETE FROM ${Tables.departments} WHERE id = ?', <Object?>[
        rows.first['id'],
      ]);
    });
    await connector.uploadTransaction((await next())!);
    expect(remote.calls, isEmpty);
    final List<DbRow> issues = await db.getAll('SELECT reason_code FROM ${Tables.syncIssues}');
    expect(issues.single['reason_code'], SyncReasons.refusedByServer);
  });

  test(
    'a payer goes to merge_row, a consent change is insert-only, a merge goes to merge_contacts',
    () async {
      identity.setMember(_member('hala'));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.payers, <String, Object?>{'kind': 'insurer', 'name': 'Acme Care'});
      });
      await connector.uploadTransaction((await next())!);
      expect(remote.calls.single.table, Tables.payers);
      expect(remote.calls.single.kind, 'PUT');
      remote.calls.clear();

      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.consentChanges, <String, Object?>{
          'consent_id': 'c1',
          'contact_id': 'p1',
          'to_status': 'opted_out',
          'source': 'reception',
        });
      });
      await connector.uploadTransaction((await next())!);
      expect(remote.calls.single.kind, 'INSERT');
      expect(remote.calls.single.table, Tables.consentChanges);
      remote.calls.clear();

      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.contactMerges, <String, Object?>{
          'survivor_id': 'p1',
          'merged_id': 'p2',
          'choices': '{"phone_e164":"merged"}',
          'reason': 'same person',
        });
      });
      await connector.uploadTransaction((await next())!);
      final _Call merge = remote.calls.single;
      expect(merge.kind, 'MERGE');
      expect(merge.data['survivor_id'], 'p1');
      expect(merge.data['merged_id'], 'p2');
      expect(merge.data['choices'], <String, dynamic>{'phone_e164': 'merged'});
      expect(merge.data['reason'], 'same person');
    },
  );

  test('a patient and its event go to the server as one transaction under the author', () async {
    await writePatient('mona', 'p1', 'Mona Test');
    clock.current = clock.current.add(const Duration(minutes: 1));
    await connector.uploadTransaction((await next())!);

    expect(remote.calls.map((_Call c) => '${c.kind}:${c.table}'), <String>[
      'PUT:contacts',
      'INSERT:events',
    ]);
    expect(remote.calls.every((_Call c) => c.memberId == 'mona'), isTrue);
    final _Call contact = remote.calls.first;
    expect(contact.data['full_name'], 'Mona Test');
    expect(contact.data.containsKey('_metadata'), isFalse);
    expect(contact.deviceTime, DateTime.utc(2026, 11, 12, 9));
    final _Call event = remote.calls.last;
    expect(event.data['data'], isA<Map<String, dynamic>>(), reason: 'JSON text became JSON');
    expect(event.data['id'], isNotNull);
    expect(await queued(), 0, reason: 'the transaction is completed');
    expect(await serverTime.read(), DateTime.utc(2026, 11, 12, 12));
  });

  test('two members on one PC: each change is sent under its own author', () async {
    await writePatient('mona', 'p1', 'Mona Test', code: 'MN-A-000001');
    await writePatient('hala', 'p2', 'Hala Test', code: 'MN-A-000002');
    await connector.uploadTransaction((await next())!);
    await connector.uploadTransaction((await next())!);
    final Map<String, Set<String>> byMember = <String, Set<String>>{};
    for (final _Call c in remote.calls.where((_Call c) => c.table == Tables.contacts)) {
      byMember.putIfAbsent(c.memberId, () => <String>{}).add(c.id);
    }
    expect(byMember, <String, Set<String>>{
      'mona': <String>{'p1'},
      'hala': <String>{'p2'},
    });
  });

  test('an update sends only the changed columns', () async {
    await writePatient('mona', 'p1', 'Mona Test');
    await connector.uploadTransaction((await next())!);
    identity.setMember(_member('mona'));
    await db.writeTransaction((DbTransaction tx) async {
      await tx.update(Tables.contacts, 'p1', <String, Object?>{'area': 'Maadi'});
    });
    remote.calls.clear();
    await connector.uploadTransaction((await next())!);
    final _Call c = remote.calls.single;
    expect(c.kind, 'PATCH');
    expect(c.data['area'], 'Maadi');
    expect(c.data.containsKey('full_name'), isFalse);
    expect(
      c.data.containsKey('updated_by'),
      isFalse,
      reason: 'same author: unchanged, and the server uses the session anyway',
    );
  });

  test(
    'a refused change is parked with everything needed to try again, and others still go',
    () async {
      await writePatient('hala', 'p-bad', 'Refused Patient', code: 'MN-A-000001');
      await writePatient('mona', 'p-ok', 'Fine Patient', code: 'MN-A-000002');
      remote.error = const PostgrestException(message: 'not_allowed', code: 'P0001');
      remote.failWhen = (_Call c) => c.memberId == 'hala';

      await connector.uploadTransaction((await next())!);
      expect(await queued(), isNot(0), reason: 'the other change is still waiting');
      await connector.uploadTransaction((await next())!);

      expect(await queued(), 0, reason: 'the queue moved on');
      expect(remote.calls.where((_Call c) => c.memberId == 'mona'), isNotEmpty);
      final List<DbRow> rows = await db.getAll('SELECT * FROM ${Tables.syncIssues}');
      expect(rows, hasLength(1));
      expect(rows.single['status'], 'open');
      expect(rows.single['reason_code'], SyncReasons.notAllowed);
      expect(rows.single['server_code'], 'not_allowed');
      expect(rows.single['member_id'], 'hala');
      expect(rows.single['kind'], 'contact_new');
      final List<dynamic> entries = jsonDecode(rows.single['entries']! as String) as List<dynamic>;
      expect(entries, hasLength(2), reason: 'the whole transaction is kept');
      expect((entries.first as Map<String, dynamic>)['data']['full_name'], 'Refused Patient');
      expect(
        (jsonDecode(rows.single['summary']! as String) as Map<String, dynamic>)['code'],
        'MN-A-000001',
      );
    },
  );

  test('a change with an audit row is sent, not parked (audit_log keeps no metadata)', () async {
    identity.setMember(_member('hala'));
    await db.writeTransaction((DbTransaction tx) async {
      final String id = await tx.insert(Tables.departments, <String, Object?>{
        'name': 'Dentistry',
        'name_i18n': '{"ar":"أسنان"}',
        'color_index': 0,
        'is_active': 1,
      });
      await tx.insert(Tables.auditLog, <String, Object?>{
        'actor_member_id': 'hala',
        'entity': 'departments',
        'entity_id': id,
        'action': 'department_changed',
        'diff': '{}',
        'at': '2026-11-13T10:00:00.000Z',
      });
    });
    await connector.uploadTransaction((await next())!);
    expect(await db.getAll('SELECT * FROM ${Tables.syncIssues}'), isEmpty);
    expect(await queued(), 0);
    expect(remote.calls.where((_Call c) => c.memberId == 'hala'), hasLength(2));
  });

  test(
    'a payment goes through record_money under its author, and money is never updated',
    () async {
      identity.setMember(_member('hala'));
      late String id;
      await db.writeTransaction((DbTransaction tx) async {
        id = await tx.insert(Tables.payments, <String, Object?>{
          'receipt_no': 'MN-A-R000001',
          'group_id': 'g1',
          'kind': 'payment',
          'contact_id': 'p1',
          'invoice_id': 'i1',
          'amount_minor': 500,
          'currency': 'EGP',
        });
      });
      await connector.uploadTransaction((await next())!);
      final _Call sent = remote.calls.single;
      expect(sent.kind, 'MONEY');
      expect(sent.memberId, 'hala');
      expect(sent.table, Tables.payments);
      expect(sent.data['id'], id);
      expect(sent.data['amount_minor'], 500);
      expect(await queued(), 0);
    },
  );

  test('no saved session for the author: parked at once, nothing sent', () async {
    await writePatient('hala', 'p1', 'No Session');
    sessions.remove('hala');
    await connector.uploadTransaction((await next())!);
    expect(remote.calls, isEmpty);
    expect(await queued(), 0);
    final DbRow issue = (await db.getAll('SELECT * FROM ${Tables.syncIssues}')).single;
    expect(issue['reason_code'], SyncReasons.memberSessionMissing);
    expect(issue['member_id'], 'hala');
  });

  group('readiness D2: a turned-off author\'s waiting money', () {
    SynapseConnector carrying() => SynapseConnector(
      credentials: connector.credentials,
      remote: remote,
      issues: issues,
      serverTime: serverTime,
      hasSession: (String id) => sessions.contains(id),
      carrierFor: (String author) async => author == 'hala' ? 'mona' : null,
    );

    Future<void> writePayment(String member) async {
      identity.setMember(_member(member));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.payments, <String, Object?>{
          'receipt_no': 'MN-A-R000009',
          'group_id': 'g9',
          'kind': 'payment',
          'contact_id': 'p1',
          'amount_minor': 700,
          'currency': 'EGP',
        });
      });
    }

    test('is handed over by another member signed in here, nothing parked', () async {
      await writePayment('hala');
      sessions.remove('hala');
      await carrying().uploadTransaction((await next())!);
      final _Call sent = remote.calls.single;
      expect(sent.kind, 'CARRY');
      expect(sent.memberId, 'mona');
      expect(sent.table, Tables.payments);
      expect(sent.data['amount_minor'], 700);
      expect(await queued(), 0);
      expect(await db.getAll('SELECT * FROM ${Tables.syncIssues}'), isEmpty);
    });

    test('only the money is handed over; the rest waits in Needs attention', () async {
      identity.setMember(_member('hala'));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.payments, <String, Object?>{
          'receipt_no': 'MN-A-R000010',
          'group_id': 'g10',
          'kind': 'payment',
          'contact_id': 'p1',
          'amount_minor': 800,
          'currency': 'EGP',
        });
        await tx.insert(Tables.contacts, <String, Object?>{
          'code': 'MN-A-000010',
          'full_name': 'Waiting Patient',
          'phone_e164': '+201000000010',
        });
      });
      sessions.remove('hala');
      await carrying().uploadTransaction((await next())!);
      expect(remote.calls.map((_Call c) => c.kind), <String>['CARRY']);
      final DbRow issue = (await db.getAll('SELECT * FROM ${Tables.syncIssues}')).single;
      expect(issue['reason_code'], SyncReasons.memberSessionMissing);
    });

    test('a refused hand-over parks everything as before', () async {
      await writePayment('hala');
      sessions.remove('hala');
      remote.error = Exception('offline');
      await carrying().uploadTransaction((await next())!);
      expect(remote.calls, isEmpty);
      final DbRow issue = (await db.getAll('SELECT * FROM ${Tables.syncIssues}')).single;
      expect(issue['reason_code'], SyncReasons.memberSessionMissing);
    });
  });

  test('a session the server ended is parked as member_session_ended', () async {
    await writePatient('hala', 'p1', 'Ended');
    remote.error = const AuthException('refresh token not found', code: 'refresh_token_not_found');
    await connector.uploadTransaction((await next())!);
    final DbRow issue = (await db.getAll('SELECT * FROM ${Tables.syncIssues}')).single;
    expect(issue['reason_code'], SyncReasons.memberSessionEnded);
    expect(await queued(), 0);
  });

  test('an expired token (PGRST301) is retried, not parked', () async {
    await writePatient('hala', 'p1', 'Expired');
    remote.error = const PostgrestException(message: 'JWT expired', code: 'PGRST301');
    await expectLater(
      connector.uploadTransaction((await next())!),
      throwsA(isA<PostgrestException>()),
    );
    expect(await queued(), isNot(0));
    expect(await db.getAll('SELECT 1 FROM ${Tables.syncIssues}'), isEmpty);
  });

  test(
    'a temporary error keeps the change and is retried; the same change then goes through',
    () async {
      await writePatient('mona', 'p1', 'Retry Me');
      remote.error = TimeoutException('offline');
      await expectLater(
        connector.uploadTransaction((await next())!),
        throwsA(isA<TimeoutException>()),
      );
      await expectLater(
        connector.uploadTransaction((await next())!),
        throwsA(isA<TimeoutException>()),
      );
      expect(await queued(), isNot(0));
      expect(await db.getAll('SELECT 1 FROM ${Tables.syncIssues}'), isEmpty);

      remote.error = null;
      await connector.uploadTransaction((await next())!);
      expect(await queued(), 0);
      expect(
        remote.calls.where((_Call c) => c.table == Tables.contacts),
        hasLength(1),
        reason: 'sent once',
      );
    },
  );

  test('an unknown error that keeps happening is parked on the 20th attempt', () async {
    await writePatient('mona', 'p1', 'Stubborn');
    remote.error = StateError('something odd');
    for (int i = 1; i < UploadClassifier.maxAttempts; i++) {
      await expectLater(connector.uploadTransaction((await next())!), throwsA(isA<StateError>()));
    }
    expect(await db.getAll('SELECT 1 FROM ${Tables.syncIssues}'), isEmpty);
    await connector.uploadTransaction((await next())!);
    final DbRow issue = (await db.getAll('SELECT * FROM ${Tables.syncIssues}')).single;
    expect(issue['reason_code'], SyncReasons.couldNotSend);
    expect(issue['attempts'], UploadClassifier.maxAttempts);
    expect(await queued(), 0);
  });

  test('a patient is never deleted by sync: a delete entry is parked', () async {
    await writePatient('mona', 'p1', 'Keep Me');
    await connector.uploadTransaction((await next())!);
    // Raw statement on the local table, as a stand-in for a delete that must never be sent.
    identity.setMember(_member('mona'));
    await db.writeTransaction((DbTransaction tx) async {
      await tx.executeLocal("DELETE FROM ${Tables.contacts} WHERE id = 'p1'");
    });
    remote.calls.clear();
    await connector.uploadTransaction((await next())!);
    expect(remote.calls, isEmpty);
    final DbRow issue = (await db.getAll('SELECT * FROM ${Tables.syncIssues}')).single;
    expect(issue['server_code'], 'delete_not_allowed');
  });

  test('parking the same transaction twice leaves one item', () async {
    await writePatient('hala', 'p1', 'Twice');
    final CrudTransaction tx = (await next())!;
    sessions.remove('hala');
    await issues.park(
      entries: tx.crud,
      reasonCode: SyncReasons.memberSessionMissing,
      serverCode: null,
      memberId: 'hala',
      attempts: 0,
    );
    await connector.uploadTransaction(tx);
    expect(await db.getAll('SELECT 1 FROM ${Tables.syncIssues}'), hasLength(1));
  });

  test('server time is only ever raised', () async {
    await serverTime.raise(DateTime.utc(2026, 11, 12, 12));
    expect(await serverTime.raise(DateTime.utc(2026, 11, 12, 10)), DateTime.utc(2026, 11, 12, 12));
    expect(await serverTime.read(), DateTime.utc(2026, 11, 12, 12));
    expect(await serverTime.raise(DateTime.utc(2026, 11, 13)), DateTime.utc(2026, 11, 13));
  });

  group('leads (specs/016 US2)', () {
    const String lead = 'lead-1';

    /// Rows as sync brings them: not in the upload queue.
    Future<void> synced(String sql, [List<Object?> args = const <Object?>[]]) async {
      await db.writeTransaction((DbTransaction tx) => tx.executeLocal(sql, args));
      await db.powerSync.execute('DELETE FROM ps_crud');
    }

    Future<void> seedLead() => synced(
      'INSERT INTO contacts (id, full_name, phone_e164, lifecycle, source) VALUES (?, ?, ?, ?, ?)',
      <Object?>[lead, 'Sara Ibrahim', '+201005550142', 'lead', 'whatsapp'],
    );

    test('offline, a link waits in the queue after its patient and goes as link_lead', () async {
      await seedLead();
      identity.setMember(_member('mona'));
      // Registration and link are one local change, made with no connection.
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.contacts, <String, Object?>{
          'id': 'p1',
          'code': 'MN-A-000001',
          'full_name': 'Sara Ibrahim',
          'phone_e164': '+201005550142',
        });
        await LocalLeadsDatasource.queueLink(tx, leadId: lead, patientId: 'p1');
      });
      final LocalLeadsDatasource leads = LocalLeadsDatasource(db: db, clock: clock);
      expect(await leads.isOnline(), isFalse);
      expect(await leads.watchLinkWaiting(lead).first, isTrue, reason: 'Will link when online');
      expect(await leads.watchLinkWaiting('p1').first, isTrue);
      // Linking again changes nothing: one link per lead.
      expect(await leads.linkLead(leadId: lead, patientId: 'p1'), isFalse);
      expect(await db.getAll('SELECT 1 FROM lead_links'), hasLength(1));

      // Back online: the patient goes first, then the link, under the same member.
      await connector.uploadTransaction((await next())!);
      expect(remote.calls.map((_Call c) => '${c.kind}:${c.table}'), <String>[
        'PUT:contacts',
        'link_lead:${Tables.leadLinks}',
      ]);
      final _Call link = remote.calls.last;
      expect(link.id, lead);
      expect(link.data['patient_id'], 'p1');
      expect(link.memberId, 'mona');
      expect(await queued(), 0);

      // The clinic merged the lead; sync brings it back and the note leaves.
      await synced(
        "UPDATE contacts SET lifecycle = 'merged', merged_into_id = 'p1' WHERE id = ?",
        <Object?>[lead],
      );
      expect(await leads.watchLinkWaiting(lead).first, isFalse);
    });

    test('a refused link is parked and does not hold up later changes', () async {
      await seedLead();
      await writePatient('mona', 'p1', 'Sara Ibrahim');
      await db.writeTransaction(
        (DbTransaction tx) => LocalLeadsDatasource.queueLink(tx, leadId: lead, patientId: 'p1'),
      );
      await writePatient('mona', 'p2', 'Other Person', code: 'MN-A-000002');
      remote
        ..error = const PostgrestException(message: 'not_allowed', code: 'P0001')
        ..failWhen = (_Call c) => c.kind == 'link_lead';
      await connector.uploadTransaction((await next())!);
      await connector.uploadTransaction((await next())!);
      expect(await db.getAll('SELECT 1 FROM ${Tables.syncIssues}'), hasLength(1));
      await connector.uploadTransaction((await next())!);
      expect(remote.calls.map((_Call c) => c.id), containsAll(<String>['p1', 'p2']));
      expect(await queued(), 0);
    });

    test('booking a lead turns it active here, but only the booking is sent', () async {
      await seedLead();
      await synced(
        "INSERT INTO opportunities (id, contact_id, subject_kind, stage) VALUES ('o1', ?, 'free', 'lead')",
        <Object?>[lead],
      );
      identity.setMember(_member('mona'));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.appointments, <String, Object?>{
          'id': 'a1',
          'contact_id': lead,
          'doctor_id': 'd1',
          'date': '2026-11-12',
          'status': 'booked',
        });
        await LeadGrowth.booked(tx, lead, clock.now());
      });
      expect(
        (await db.getOptional('SELECT lifecycle FROM contacts WHERE id = ?', <Object?>[
          lead,
        ]))!['lifecycle'],
        'active',
      );
      expect(
        (await db.getOptional("SELECT stage FROM opportunities WHERE id = 'o1'"))!['stage'],
        'booked',
      );
      await connector.uploadTransaction((await next())!);
      expect(remote.calls.map((_Call c) => '${c.kind}:${c.table}'), <String>['PUT:appointments']);
    });
  });

  group('ad settings (specs/018)', () {
    Future<void> synced(String sql, [List<Object?> args = const <Object?>[]]) async {
      await db.writeTransaction((DbTransaction tx) => tx.executeLocal(sql, args));
      await db.powerSync.execute('DELETE FROM ps_crud');
    }

    test(
      'only the owner\'s send-outcomes switch goes up, through merge_row as true/false',
      () async {
        await synced(
          "INSERT INTO ad_settings (id, mode, state, send_outcomes) VALUES ('as1', 'sample', 'connected', 1)",
        );
        identity.setMember(_member('hala'));
        await db.writeTransaction((DbTransaction tx) async {
          await tx.update(Tables.adSettings, 'as1', <String, Object?>{'send_outcomes': 0});
        });
        await connector.uploadTransaction((await next())!);
        final _Call call = remote.calls.single;
        expect('${call.kind}:${call.table}', 'PATCH:ad_settings');
        expect(call.data['send_outcomes'], false);
        expect(await queued(), 0);
      },
    );

    test('any other ad column or table is the server\'s: parked, never sent', () async {
      await synced(
        "INSERT INTO ad_settings (id, mode, state, send_outcomes) VALUES ('as1', 'off', 'not_connected', 1)",
      );
      identity.setMember(_member('hala'));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.update(Tables.adSettings, 'as1', <String, Object?>{'mode': 'live'});
      });
      await connector.uploadTransaction((await next())!);
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.adSettings, <String, Object?>{'mode': 'live', 'send_outcomes': 1});
      });
      await connector.uploadTransaction((await next())!);
      expect(remote.calls, isEmpty);
      final List<DbRow> issues = await db.getAll('SELECT reason_code FROM ${Tables.syncIssues}');
      expect(issues, hasLength(2));
    });
  });

  group('growth reports (specs/019)', () {
    Future<void> synced(String sql, [List<Object?> args = const <Object?>[]]) async {
      await db.writeTransaction((DbTransaction tx) => tx.executeLocal(sql, args));
      await db.powerSync.execute('DELETE FROM ps_crud');
    }

    test('hiding an alert sends only its hidden columns through merge_row', () async {
      await synced(
        "INSERT INTO growth_alerts (id, kind, audience, subject_key) VALUES ('al1', 'late_messages', 'growth', 'clinic')",
      );
      identity.setMember(_member('hala'));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.update(Tables.growthAlerts, 'al1', <String, Object?>{
          'hidden_until': '2026-12-02T10:00:00Z',
          'hidden_by': 'hala',
        });
      });
      await connector.uploadTransaction((await next())!);
      final _Call call = remote.calls.single;
      expect('${call.kind}:${call.table}', 'PATCH:growth_alerts');
      expect(call.data['hidden_until'], '2026-12-02T10:00:00Z');
      expect(call.data.containsKey('closed_at'), isFalse);
      expect(await queued(), 0);
    });

    test(
      'a suggestion mark goes up as an insert; a server row of the Growth tables never',
      () async {
        identity.setMember(_member('hala'));
        await db.writeTransaction((DbTransaction tx) async {
          await tx.insert(Tables.growthSuggestionMarks, <String, Object?>{
            'id': 'gm1',
            'org_id': 'o1',
            'rule_key': 'recall_not_booked',
            'subject_key': '',
            'mark': 'not_now',
          });
        });
        await connector.uploadTransaction((await next())!);
        expect(
          '${remote.calls.single.kind}:${remote.calls.single.table}',
          'PUT:growth_suggestion_marks',
        );
        await synced(
          "INSERT INTO growth_months (id, kind, part, amount_minor) VALUES ('gmo', 'earned', 'ads', 1)",
        );
        await db.powerSync.execute("UPDATE growth_months SET amount_minor = 2 WHERE id = 'gmo'");
        await connector.uploadTransaction((await next())!);
        await synced(
          "INSERT INTO growth_alerts (id, kind, audience, subject_key) VALUES ('al2', 'tracking', 'growth', 'clinic')",
        );
        await db.writeTransaction((DbTransaction tx) async {
          await tx.update(Tables.growthAlerts, 'al2', <String, Object?>{
            'closed_at': '2026-11-25T00:00:00Z',
          });
        });
        await connector.uploadTransaction((await next())!);
        expect(remote.calls, hasLength(1));
        final List<DbRow> issues = await db.getAll('SELECT reason_code FROM ${Tables.syncIssues}');
        expect(issues, hasLength(2));
      },
    );

    test('a suggestion call task carries only the columns of its route; a flow its group but never who set it', () async {
      identity.setMember(_member('hala'));
      await db.writeTransaction((DbTransaction tx) async {
        await tx.insert(Tables.flowTasks, <String, Object?>{
          'id': 't1',
          'org_id': 'o1',
          'contact_id': 'c1',
          'kind': 'call',
          'status': 'open',
          'suggestion_key': 'recall_not_booked',
          'title_en': 'Call: recall not booked',
          'run_id': null,
          'outcome': null,
        });
      });
      await connector.uploadTransaction((await next())!);
      final _Call task = remote.calls.single;
      expect('${task.kind}:${task.table}', 'PUT:flow_tasks');
      expect(
        task.data.keys.toSet().difference(<String>{
          'org_id',
          'contact_id',
          'kind',
          'status',
          'suggestion_key',
          'title_en',
          'created_at',
          'created_by',
          'updated_at',
          'updated_by',
          'device_id',
        }),
        isEmpty,
      );
      await synced(
        "INSERT INTO flows (id, key, state, report_group) VALUES ('f1', 'recall', 'active', 'care')",
      );
      await db.writeTransaction((DbTransaction tx) async {
        await tx.update(Tables.flows, 'f1', <String, Object?>{
          'report_group': 'bring_back',
          'report_group_by': 'hala',
        });
      });
      await connector.uploadTransaction((await next())!);
      final _Call flow = remote.calls.last;
      expect('${flow.kind}:${flow.table}', 'PATCH:flows');
      expect(flow.data['report_group'], 'bring_back');
      expect(flow.data.containsKey('report_group_by'), isFalse);
    });
  });
}
