import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart'
    show AuthException, AuthRetryableFetchException, PostgrestException;
import 'package:synapse/core/sync/data/upload_classifier.dart';

class _Row {
  const _Row(this.name, this.error, this.action, {this.reason, this.serverCode, this.attempts = 1});

  final String name;
  final Object error;
  final UploadAction action;
  final String? reason;
  final String? serverCode;
  final int attempts;
}

/// One row per line of the failure table in specs/002 research R6.
void main() {
  // A token that stays refused is a sign-in that no longer works: it is parked after the usual
  // number of tries instead of being sent forever.
  test('a token that stays refused is parked on the 20th attempt', () {
    const PostgrestException e = PostgrestException(message: 'JWT expired', code: 'PGRST301');
    expect(UploadClassifier.classify(e, attempts: 19).action, UploadAction.retry);
    final UploadDecision d = UploadClassifier.classify(e, attempts: 20);
    expect(d.action, UploadAction.park);
    expect(d.reasonCode, SyncReasons.memberSessionEnded);
  });

  final List<_Row> table = <_Row>[
    // retry
    _Row('timeout', TimeoutException('x'), UploadAction.retry),
    const _Row('no network', SocketException('x'), UploadAction.retry),
    const _Row('tls', HandshakeException('x'), UploadAction.retry),
    _Row('auth fetch offline', AuthRetryableFetchException(message: 'x'), UploadAction.retry),
    const _Row('HTTP 500', PostgrestException(message: 'x', code: '500'), UploadAction.retry),
    const _Row('HTTP 503', PostgrestException(message: 'x', code: '503'), UploadAction.retry),
    const _Row('HTTP 429', PostgrestException(message: 'x', code: '429'), UploadAction.retry),
    const _Row(
      'token expired',
      PostgrestException(message: 'JWT expired', code: 'PGRST301'),
      UploadAction.retry,
    ),
    const _Row('deadlock', PostgrestException(message: 'x', code: '40P01'), UploadAction.retry),
    const _Row(
      'serialisation failure',
      PostgrestException(message: 'x', code: '40001'),
      UploadAction.retry,
    ),
    const _Row(
      'statement cancelled',
      PostgrestException(message: 'x', code: '57014'),
      UploadAction.retry,
    ),
    _Row('unknown error, first attempt', StateError('x'), UploadAction.retry),
    _Row('unknown error, 19th attempt', StateError('x'), UploadAction.retry, attempts: 19),
    // park
    const _Row(
      'the app itself refuses to send (delete of a patient)',
      ChangeNotSendable('delete_not_allowed'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: 'delete_not_allowed',
    ),
    const _Row(
      'session refresh refused (disabled, revoked)',
      AuthException('refresh token not found', code: 'refresh_token_not_found'),
      UploadAction.park,
      reason: SyncReasons.memberSessionEnded,
      serverCode: 'refresh_token_not_found',
    ),
    const _Row(
      'row security',
      PostgrestException(message: 'new row violates row-level security policy', code: '42501'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: '42501',
    ),
    const _Row(
      'unique violation',
      PostgrestException(message: 'x', code: '23505'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: '23505',
    ),
    const _Row(
      'foreign key violation',
      PostgrestException(message: 'x', code: '23503'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: '23503',
    ),
    const _Row(
      'not null violation',
      PostgrestException(message: 'x', code: '23502'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: '23502',
    ),
    const _Row(
      'a rule raised by a function: the short code is kept, not a message',
      PostgrestException(message: 'not_allowed', code: 'P0001'),
      UploadAction.park,
      reason: SyncReasons.notAllowed,
      serverCode: 'not_allowed',
    ),
    const _Row(
      'actor mismatch',
      PostgrestException(message: 'actor_mismatch', code: 'P0001'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: 'actor_mismatch',
    ),
    const _Row(
      'invalid input',
      PostgrestException(message: 'x', code: '22P02'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: '22P02',
    ),
    const _Row(
      'PostgREST 4xx',
      PostgrestException(message: 'x', code: 'PGRST116'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: 'PGRST116',
    ),
    const _Row(
      'HTTP 400',
      PostgrestException(message: 'x', code: '400'),
      UploadAction.park,
      reason: SyncReasons.refusedByServer,
      serverCode: '400',
    ),
    _Row(
      'unknown error, 20th attempt',
      StateError('x'),
      UploadAction.park,
      reason: SyncReasons.couldNotSend,
      attempts: 20,
    ),
    const _Row(
      'unknown Postgres code, 20th attempt',
      PostgrestException(message: 'x', code: 'XX000'),
      UploadAction.park,
      reason: SyncReasons.couldNotSend,
      serverCode: 'XX000',
      attempts: 20,
    ),
    // slice 003: the clinic's rules and checks
    const _Row(
      'a rule of the clinic refuses the change',
      PostgrestException(message: 'not_allowed', code: 'P0001'),
      UploadAction.park,
      reason: 'not_allowed',
      serverCode: 'not_allowed',
    ),
    const _Row(
      'a check of the clinic refuses a value',
      PostgrestException(message: 'price_minor_check', code: '23514'),
      UploadAction.park,
      reason: 'invalid_value',
      serverCode: '23514',
    ),
    const _Row(
      'a patient merged into another record is parked as contact_merged',
      PostgrestException(message: 'contact_merged', code: 'P0009'),
      UploadAction.park,
      reason: 'contact_merged',
      serverCode: 'P0009',
    ),
    const _Row(
      'a merge chain that is too long needs attention',
      PostgrestException(message: 'merge_chain_too_long', code: 'P0010'),
      UploadAction.park,
      reason: 'refused_by_server',
      serverCode: 'merge_chain_too_long',
    ),
    const _Row(
      'pregnancy on a non-female patient is parked',
      PostgrestException(message: 'pregnancy_needs_female', code: 'P0011'),
      UploadAction.park,
      reason: 'pregnancy_needs_female',
      serverCode: 'P0011',
    ),
    const _Row(
      'a merge with an open queue ticket is parked',
      PostgrestException(message: 'merge_ticket_open', code: 'P0012'),
      UploadAction.park,
      reason: 'merge_ticket_open',
      serverCode: 'P0012',
    ),
  ];

  for (final _Row row in table) {
    test(row.name, () {
      final UploadDecision d = UploadClassifier.classify(row.error, attempts: row.attempts);
      expect(d.action, row.action, reason: d.toString());
      expect(d.reasonCode, row.reason);
      expect(d.serverCode, row.serverCode);
    });
  }

  test('the server saying licence_ended parks the change as licence_ended', () {
    final UploadDecision d = UploadClassifier.classify(
      const PostgrestException(message: 'licence_ended', code: 'P0001'),
      attempts: 1,
    );
    expect(d.action, UploadAction.park);
    expect(d.reasonCode, 'licence_ended');
    expect(d.serverCode, 'licence_ended');
  });

  test(
    'a row-security refusal on price_changes or queue_moves is licence_ended only when the licence cannot write',
    () {
      const PostgrestException refused = PostgrestException(message: 'rls', code: '42501');
      for (final String t in <String>['price_changes', 'queue_moves']) {
        expect(
          UploadClassifier.classify(refused, attempts: 1, table: t, canWrite: false).reasonCode,
          'licence_ended',
        );
        expect(
          UploadClassifier.classify(refused, attempts: 1, table: t).reasonCode,
          'refused_by_server',
        );
      }
      expect(
        UploadClassifier.classify(
          refused,
          attempts: 1,
          table: 'invoices',
          canWrite: false,
        ).reasonCode,
        'refused_by_server',
      );
    },
  );

  test('no decision ever carries a server message or patient data', () {
    final UploadDecision d = UploadClassifier.classify(
      const PostgrestException(
        message:
            'duplicate key value violates unique constraint "contacts_org_code_key" Key (code)=(MN-A-000001) Mona Ali',
        code: '23505',
      ),
      attempts: 1,
    );
    expect(d.toString(), isNot(contains('Mona')));
    expect(d.serverCode, '23505');
  });
}
