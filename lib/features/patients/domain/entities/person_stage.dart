/// Where a person is on the way from first message to loyal patient (specs/031 Person API). Worked out by the
/// server from what really happened (`contacts.stage`); never typed, except "not interested" and "contacted",
/// which staff set by hand with a reason (`person_set_stage`).
enum PersonStage {
  newLead('new'),
  contacted('contacted'),
  booked('booked'),
  patient('patient'),
  inTreatment('in_treatment'),
  dormant('dormant'),
  lost('lost'),
  archived('archived');

  const PersonStage(this.value);

  /// The server's `contacts.stage`.
  final String value;

  static PersonStage? fromValue(Object? v) {
    for (final PersonStage s in values) {
      if (s.value == v) {
        return s;
      }
    }
    return null;
  }

  /// The stage of a `contacts` row. A row synced before the server worked the stage out reads from its
  /// lifecycle: a lead is new, a merged or archived record is archived, anyone else a patient.
  static PersonStage fromRow({required Object? stage, required Object? lifecycle}) {
    final PersonStage? s = fromValue(stage);
    if (s != null) {
      return s;
    }
    return switch (lifecycle) {
      'lead' => newLead,
      'merged' || 'archived' => archived,
      _ => patient,
    };
  }

  /// Not a patient yet: shown with the leads.
  bool get isLead => this == newLead || this == contacted || this == booked;
}

/// How a person whose main number belongs to someone else is related to that number's primary owner
/// (`contacts.phone_relation`). [unknown]: a source gave a different name on a known number and reception has
/// still to answer "same person, or who?".
enum PhoneRelation {
  son('son'),
  daughter('daughter'),
  husband('husband'),
  wife('wife'),
  father('father'),
  mother('mother'),
  brother('brother'),
  sister('sister'),
  relative('relative'),
  companion('companion'),
  other('other'),
  unknown('unknown');

  const PhoneRelation(this.value);

  final String value;

  /// What staff can choose (everything but [unknown]).
  static const List<PhoneRelation> choices = <PhoneRelation>[
    son,
    daughter,
    husband,
    wife,
    father,
    mother,
    brother,
    sister,
    relative,
    companion,
    other,
  ];

  static PhoneRelation? fromValue(Object? v) {
    for (final PhoneRelation r in values) {
      if (r.value == v) {
        return r;
      }
    }
    return null;
  }
}
