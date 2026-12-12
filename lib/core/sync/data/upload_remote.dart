import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException, SupabaseClient;
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';

/// What the upload connector sends to the server, with the session of the member who made the
/// change. Every method throws; the connector classifies the error (retry or park).
abstract class UploadRemote {
  /// `merge_row` (slice 003): the same rule for the catalog and doctor tables. Returns the
  /// server's time.
  Future<DateTime?> mergeRow({
    required String memberId,
    required String table,
    required String id,
    required String op,
    required Map<String, dynamic> data,
    required DateTime deviceTime,
  });

  /// `merge_contact`: the server applies each column only if it was made later than the value
  /// it holds. Returns the server's time.
  Future<DateTime?> mergeContact({
    required String memberId,
    required String id,
    required String op,
    required Map<String, dynamic> data,
    required DateTime deviceTime,
  });

  /// `merge_contacts` (slice 009): folds the patient [mergedId] into [survivorId]. [id] is the
  /// ledger row id, so sending the same merge twice has no effect.
  Future<void> mergeContacts({
    required String memberId,
    required String id,
    required String survivorId,
    required String mergedId,
    required Map<String, dynamic> choices,
    required String reason,
    required DateTime deviceTime,
  });

  /// Insert-only rows (`events`, `audit_log`): sending one twice has no effect.
  Future<void> insertIgnoringDuplicates({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  });

  /// `record_security_event`: a wrong-PIN (or approver-PIN, clock) note. The server records it as the member whose
  /// session sends it, about the member named in the row (QA fix B: the PIN's owner is often not the session).
  Future<void> recordSecurityEvent({required String memberId, required Map<String, dynamic> row});

  /// `record_money` (slice 005): invoices, their lines and voids, and payments. The server keeps
  /// every well-formed row and flags rule breaches for the owner; sending a row twice has no effect.
  Future<void> recordMoney({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  });

  /// `record_expense`: one expense (specs/014), kept even when it breaks a rule (then flagged).
  Future<void> recordExpense({required String memberId, required Map<String, dynamic> row});

  /// `record_vendor_bill`: one bill a vendor sent on account (insert-only; the same id twice is a
  /// duplicate).
  Future<void> recordVendorBill({required String memberId, required Map<String, dynamic> row});

  /// `save_payment_schedule` (specs/032 §D): an instalment agreement, new or edited (a PATCH carries only
  /// the changed columns; the server lays them over its row and checks the totals).
  Future<void> savePaymentSchedule({required String memberId, required Map<String, dynamic> row});

  /// `record_doctor_money`: one payout, advance or adjustment (specs/015), kept and flagged when it
  /// breaks a rule; the same id twice is a duplicate.
  Future<void> recordDoctorMoney({required String memberId, required Map<String, dynamic> row});

  /// `carry_money_row` (readiness D2): a money row whose author was turned off, handed over by the
  /// member [memberId] working on this PC. The server holds it for review; it never enters the books.
  Future<void> carryMoneyRow({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  });

  /// `record_doctor_earnings`: the earning rows of one source (specs/015); rows already there are
  /// skipped.
  Future<void> recordDoctorEarnings({
    required String memberId,
    required List<Map<String, dynamic>> rows,
  });

  /// `tag_contact` / `untag_contact` (specs/016): one tag on one person; the server keeps the history.
  Future<void> tagContact({
    required String memberId,
    required String contactId,
    required String tagId,
    String? expiresAt,
  });
  Future<void> untagContactRow({required String memberId, required String id});

  /// `link_lead` (specs/016): the lead joins the patient; its conversations, ad touches, journeys and
  /// tags move to the patient and the lead becomes `merged`. Linking an already merged lead is a no-op.
  Future<void> linkLead({
    required String memberId,
    required String leadId,
    required String patientId,
  });

  /// `record_manual_message` / `mark_manual_message` (specs/016): a message sent by hand from the
  /// assistant's own WhatsApp, then its outcome (`sent` or `no_whatsapp`).
  Future<void> recordManualMessage({
    required String memberId,
    required String id,
    required String contactId,
    required String text,
  });
  Future<void> markManualMessage({
    required String memberId,
    required String id,
    required String outcome,
  });

  /// `server_now`: the server's clock, also recording that this PC was seen.
  Future<DateTime?> serverNow({
    required String memberId,
    required String deviceId,
    required String appVersion,
  });

  /// `device_heartbeat` (review D item 19): the server time and whether this PC is still part of the clinic
  /// (`active`, `leaving` while a replaced PC sends its last work, `revoked` once it must be erased). Sends the
  /// OS, the app version and the PC's own time (its clock skew, review D item 23).
  Future<({DateTime? now, String status})> deviceHeartbeat({
    required String memberId,
    required String deviceId,
    required String appVersion,
    required String os,
    required String osVersion,
    required DateTime pcTime,
  });
}

class SupabaseUploadRemote implements UploadRemote {
  const SupabaseUploadRemote({required this.pool});

  final MemberSessionPool pool;

  SupabaseClient _client(String memberId) {
    final SupabaseClient? c = pool.clientFor(memberId);
    if (c == null) {
      throw const NoActiveMemberException();
    }
    return c;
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
    final dynamic result = await _client(memberId).rpc(
      'merge_row',
      params: <String, dynamic>{
        'p_table': table,
        'p_id': id,
        'p_op': op,
        'p_data': data,
        'p_device_ts': deviceTime.toUtc().toIso8601String(),
      },
    );
    return result is String ? DateTime.tryParse(result) : null;
  }

  @override
  Future<DateTime?> mergeContact({
    required String memberId,
    required String id,
    required String op,
    required Map<String, dynamic> data,
    required DateTime deviceTime,
  }) async {
    final dynamic result = await _client(memberId).rpc(
      'merge_contact',
      params: <String, dynamic>{
        'p_id': id,
        'p_op': op,
        'p_data': data,
        'p_device_ts': deviceTime.toUtc().toIso8601String(),
      },
    );
    return result is String ? DateTime.tryParse(result) : null;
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
    await _client(memberId).rpc(
      'merge_contacts',
      params: <String, dynamic>{
        'p_id': id,
        'p_a': survivorId,
        'p_b': mergedId,
        'p_choices': choices,
        'p_reason': reason,
        'p_device_ts': deviceTime.toUtc().toIso8601String(),
      },
    );
  }

  @override
  Future<void> insertIgnoringDuplicates({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  }) async {
    if (table == Tables.auditLog) {
      // Members cannot read the audit log, and Postgres checks the read rule of a table for an
      // insert that names a conflict column, so "insert or ignore" was refused for every audit row
      // (42501) and the whole change was set aside. A plain insert needs only the insert rule; a
      // row that is already there answers "duplicate", which means it was sent before.
      try {
        await _client(memberId).from(table).insert(row);
      } on PostgrestException catch (e) {
        if (e.code != '23505') {
          rethrow;
        }
      }
      return;
    }
    await _client(memberId).from(table).upsert(row, onConflict: 'id', ignoreDuplicates: true);
  }

  @override
  Future<void> recordSecurityEvent({
    required String memberId,
    required Map<String, dynamic> row,
  }) async {
    await _client(memberId).rpc('record_security_event', params: <String, dynamic>{'p_row': row});
  }

  @override
  Future<void> recordMoney({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  }) async {
    await _client(
      memberId,
    ).rpc('record_money', params: <String, dynamic>{'p_table': table, 'p_row': row});
  }

  @override
  Future<void> recordExpense({required String memberId, required Map<String, dynamic> row}) async {
    await _client(memberId).rpc('record_expense', params: <String, dynamic>{'p_row': row});
  }

  @override
  Future<void> recordVendorBill({
    required String memberId,
    required Map<String, dynamic> row,
  }) async {
    await _client(memberId).rpc('record_vendor_bill', params: <String, dynamic>{'p_row': row});
  }

  @override
  Future<void> savePaymentSchedule({
    required String memberId,
    required Map<String, dynamic> row,
  }) async {
    await _client(memberId).rpc('save_payment_schedule', params: <String, dynamic>{'p_row': row});
  }

  @override
  Future<void> recordDoctorMoney({
    required String memberId,
    required Map<String, dynamic> row,
  }) async {
    await _client(memberId).rpc('record_doctor_money', params: <String, dynamic>{'p_row': row});
  }

  @override
  Future<void> carryMoneyRow({
    required String memberId,
    required String table,
    required Map<String, dynamic> row,
  }) async {
    await _client(
      memberId,
    ).rpc('carry_money_row', params: <String, dynamic>{'p_table': table, 'p_row': row});
  }

  @override
  Future<void> recordDoctorEarnings({
    required String memberId,
    required List<Map<String, dynamic>> rows,
  }) async {
    await _client(
      memberId,
    ).rpc('record_doctor_earnings', params: <String, dynamic>{'p_rows': rows});
  }

  @override
  Future<void> tagContact({
    required String memberId,
    required String contactId,
    required String tagId,
    String? expiresAt,
  }) async {
    await _client(memberId).rpc(
      'tag_contact',
      params: <String, dynamic>{'p_contact': contactId, 'p_tag': tagId, 'p_expires': expiresAt},
    );
  }

  @override
  Future<void> untagContactRow({required String memberId, required String id}) async {
    await _client(memberId).rpc('untag_contact_row', params: <String, dynamic>{'p_id': id});
  }

  @override
  Future<void> linkLead({
    required String memberId,
    required String leadId,
    required String patientId,
  }) async {
    await _client(
      memberId,
    ).rpc('link_lead', params: <String, dynamic>{'p_lead': leadId, 'p_patient': patientId});
  }

  @override
  Future<void> recordManualMessage({
    required String memberId,
    required String id,
    required String contactId,
    required String text,
  }) async {
    await _client(memberId).rpc(
      'record_manual_message',
      params: <String, dynamic>{'p_id': id, 'p_contact': contactId, 'p_text': text},
    );
  }

  @override
  Future<void> markManualMessage({
    required String memberId,
    required String id,
    required String outcome,
  }) async {
    await _client(
      memberId,
    ).rpc('mark_manual_message', params: <String, dynamic>{'p_id': id, 'p_outcome': outcome});
  }

  @override
  Future<DateTime?> serverNow({
    required String memberId,
    required String deviceId,
    required String appVersion,
  }) async {
    final dynamic result = await _client(memberId).rpc(
      'server_now',
      params: <String, dynamic>{'p_device_id': deviceId, 'p_app_version': appVersion},
    );
    return result is String ? DateTime.tryParse(result) : null;
  }

  @override
  Future<({DateTime? now, String status})> deviceHeartbeat({
    required String memberId,
    required String deviceId,
    required String appVersion,
    required String os,
    required String osVersion,
    required DateTime pcTime,
  }) async {
    final dynamic result = await _client(memberId).rpc(
      'device_heartbeat',
      params: <String, dynamic>{
        'p_device_id': deviceId,
        'p_app_version': appVersion,
        'p_os': os,
        'p_os_version': osVersion,
        'p_pc_time': pcTime.toUtc().toIso8601String(),
      },
    );
    if (result is! Map) {
      return (now: null, status: 'unknown');
    }
    return (
      now: DateTime.tryParse((result['now'] as String?) ?? ''),
      status: (result['status'] as String?) ?? 'unknown',
    );
  }
}
