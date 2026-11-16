import 'package:equatable/equatable.dart';
import 'package:synapse/core/licence/domain/entities/licence_contact.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/entities/licence_result.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_strip.dart';

/// Everything the app needs to know about the licence right now (data-model §2.4).
class LicenceView extends Equatable {
  const LicenceView({
    required this.rule,
    required this.offlineDays,
    required this.offlineReadOnly,
    required this.clockLooksWrong,
    required this.strip,
    required this.period,
    required this.contact,
    this.serverSeenAt,
  });

  /// Active, no row, online: what the app starts with and falls back to on a read error.
  const LicenceView.open()
    : rule = const LicenceResult.noRow(),
      offlineDays = 0,
      offlineReadOnly = false,
      clockLooksWrong = false,
      strip = const NoStrip(),
      period = null,
      contact = LicenceContact.builtIn,
      serverSeenAt = null;

  final LicenceResult rule;
  final int offlineDays;
  final bool offlineReadOnly;
  final bool clockLooksWrong;
  final LicenceStrip strip;
  final LicencePeriod? period;
  final LicenceContact contact;

  /// When this PC last reached the server (for "last connected" on the Licence page).
  final DateTime? serverSeenAt;

  LicenceState get state => rule.state;
  DateTime? get endsOn => rule.endsOn;
  DateTime? get graceUntil => rule.graceUntil;
  int? get daysLeft => rule.daysLeft;
  LicenceState? get pendingStatus => rule.pendingStatus;
  bool get hasRow => rule.hasRow;
  bool get canWrite => rule.canWrite && !offlineReadOnly;
  bool get canPrint => rule.canPrint;
  bool get canExport => true;

  LicenceView copyWith({LicenceStrip? strip}) => LicenceView(
    rule: rule,
    offlineDays: offlineDays,
    offlineReadOnly: offlineReadOnly,
    clockLooksWrong: clockLooksWrong,
    strip: strip ?? this.strip,
    period: period,
    contact: contact,
    serverSeenAt: serverSeenAt,
  );

  LicenceView withRule(LicenceResult next) => LicenceView(
    rule: next,
    offlineDays: offlineDays,
    offlineReadOnly: offlineReadOnly,
    clockLooksWrong: clockLooksWrong,
    strip: strip,
    period: period,
    contact: contact,
    serverSeenAt: serverSeenAt,
  );

  @override
  List<Object?> get props => <Object?>[
    rule,
    offlineDays,
    offlineReadOnly,
    clockLooksWrong,
    strip,
    period,
    contact,
    serverSeenAt,
  ];
}
