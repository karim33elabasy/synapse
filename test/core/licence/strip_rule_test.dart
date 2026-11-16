import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/licence_strip_rule.dart';

LicenceView _v({
  LicenceState state = LicenceState.active,
  int? daysLeft,
  LicenceState? pending,
  int offline = 0,
  bool offlineRo = false,
  bool wrong = false,
  DateTime? ends,
  DateTime? grace,
}) => LicenceView(
  rule: LicenceResult(
    state: state,
    endsOn: ends ?? DateTime.utc(2026, 11, 3),
    graceUntil: grace,
    daysLeft: daysLeft,
    canWrite: state != LicenceState.expired && state != LicenceState.suspended,
    canPrint: state != LicenceState.suspended,
    canExport: true,
    pendingStatus: pending,
    hasRow: true,
  ),
  offlineDays: offline,
  offlineReadOnly: offlineRo,
  clockLooksWrong: wrong,
  strip: const NoStrip(),
  period: null,
  contact: LicenceContact.builtIn,
);

void main() {
  LicenceStrip pick(LicenceView v, {bool admin = true}) =>
      LicenceStripRule.pick(v, canManageClinic: admin);

  test('suspended wins over everything', () {
    expect(
      pick(_v(state: LicenceState.suspended, offlineRo: true, wrong: true)),
      isA<SuspendedStrip>(),
    );
  });

  test('expired beats offline read-only, for everyone', () {
    expect(pick(_v(state: LicenceState.expired), admin: false), isA<ExpiredStrip>());
  });

  test('offline read-only beats pending and warnings', () {
    expect(
      pick(_v(offlineRo: true, offline: 15, pending: LicenceState.suspended)),
      isA<OfflineReadOnlyStrip>(),
    );
  });

  test('pending suspension shows to all, pending expiry only to clinic managers', () {
    expect(pick(_v(pending: LicenceState.suspended), admin: false), isA<PendingSuspensionStrip>());
    expect(pick(_v(pending: LicenceState.expired)), isA<PendingExpiryStrip>());
    expect(pick(_v(pending: LicenceState.expired), admin: false), isA<NoStrip>());
  });

  test('offline warning shows to all, before grace', () {
    expect(
      pick(
        _v(state: LicenceState.grace, offline: 11, grace: DateTime.utc(2026, 11, 10)),
        admin: false,
      ),
      isA<OfflineWarnStrip>(),
    );
  });

  test('grace needs clinic manager', () {
    final LicenceView v = _v(
      state: LicenceState.grace,
      daysLeft: 5,
      grace: DateTime.utc(2026, 11, 10),
    );
    expect(pick(v), isA<InGraceStrip>());
    expect(pick(v, admin: false), isA<NoStrip>());
  });

  test('ending soon at 14 days or fewer, not 15, and trial wording', () {
    expect(pick(_v(daysLeft: 14)), isA<EndingSoonStrip>());
    expect(pick(_v(daysLeft: 15)), isA<NoStrip>());
    expect((pick(_v(state: LicenceState.trial, daysLeft: 3)) as EndingSoonStrip).isTrial, isTrue);
    expect(pick(_v(daysLeft: 3), admin: false), isA<NoStrip>());
  });

  test('clock wrong is last', () {
    expect(pick(_v(wrong: true), admin: false), isA<ClockWrongStrip>());
    expect(pick(_v(wrong: true, daysLeft: 2)), isA<EndingSoonStrip>());
  });
}
