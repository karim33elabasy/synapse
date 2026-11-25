import 'package:equatable/equatable.dart';

/// Where a journey stands (`opportunities.stage`, specs/016 data model).
enum JourneyStage {
  lead('lead'),
  booked('booked'),
  attended('attended'),
  plan('plan'),
  completed('completed'),
  returned('returned'),
  lost('lost');

  const JourneyStage(this.value);

  final String value;

  static JourneyStage fromValue(Object? v) =>
      JourneyStage.values.firstWhere((JourneyStage s) => s.value == v, orElse: () => lead);
}

/// What a journey is about: one of the clinic's specialties, one of its services, or a few words.
enum JourneySubjectKind {
  department('department'),
  item('item'),
  free('free');

  const JourneySubjectKind(this.value);

  final String value;

  static JourneySubjectKind fromValue(Object? v) => JourneySubjectKind.values.firstWhere(
    (JourneySubjectKind k) => k.value == v,
    orElse: () => free,
  );
}

/// One need of one person ("an implant for himself"), with its own stage (`opportunities`).
class JourneyEntity extends Equatable {
  const JourneyEntity({
    required this.id,
    required this.contactId,
    required this.subjectKind,
    required this.stage,
    required this.openedAt,
    required this.stageAt,
    this.subjectId,
    this.subjectText,
    this.subjectName,
    this.subjectNameI18n = const <String, String>{},
    this.lostReason,
    this.lostReasonCode,
  });

  final String id;
  final String contactId;
  final JourneySubjectKind subjectKind;
  final String? subjectId;

  /// The few words of a free subject.
  final String? subjectText;

  /// The specialty's or service's name, read from the clinic's lists.
  final String? subjectName;
  final Map<String, String> subjectNameI18n;
  final JourneyStage stage;

  /// The optional note of a lost journey (older journeys hold only this text: "Other (written)").
  final String? lostReason;

  /// Why a lost journey was lost, one of [JourneyLostReason] (specs/019 FR-023); null for older journeys.
  final JourneyLostReason? lostReasonCode;
  final DateTime openedAt;
  final DateTime stageAt;

  /// The subject in [languageCode]; null when the journey has none yet (the one opened with a lead).
  String? subjectIn(String languageCode) {
    if (subjectKind == JourneySubjectKind.free) {
      final String t = (subjectText ?? '').trim();
      return t.isEmpty ? null : t;
    }
    final String? tr = subjectNameI18n[languageCode];
    if (tr != null && tr.trim().isNotEmpty) {
      return tr;
    }
    final String n = (subjectName ?? '').trim();
    return n.isEmpty ? null : n;
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    contactId,
    subjectKind,
    subjectId,
    subjectText,
    subjectName,
    subjectNameI18n,
    stage,
    lostReason,
    lostReasonCode,
    openedAt,
    stageAt,
  ];
}

/// The short list of reasons a journey is lost (specs/019 FR-023): they feed the Growth funnel's table of why
/// people were lost. [value] is the server's `opportunities.lost_reason_code`.
enum JourneyLostReason {
  price('price'),
  otherClinic('other_clinic'),
  farOrTiming('far_or_timing'),
  fear('fear'),
  later('later'),
  noAnswer('no_answer'),
  wrongNumber('wrong_number'),
  notInterested('not_interested'),
  other('other');

  const JourneyLostReason(this.value);

  final String value;

  static JourneyLostReason? fromValue(Object? v) {
    for (final JourneyLostReason r in values) {
      if (r.value == v) {
        return r;
      }
    }
    return null;
  }
}
