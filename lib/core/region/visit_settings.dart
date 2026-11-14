/// How strictly checkout asks for a diagnosis (specs/visit-flow §3.7).
enum DiagnosisRule {
  off('off'),
  ask('ask'),
  required('required');

  const DiagnosisRule(this.value);
  final String value;

  static DiagnosisRule of(Object? v) =>
      DiagnosisRule.values.firstWhere((DiagnosisRule r) => r.value == v, orElse: () => ask);
}

/// How booking picks the doctor: by specialty, by doctor, or both tabs.
enum BookBy {
  both('both'),
  doctor('doctor'),
  specialty('specialty');

  const BookBy(this.value);
  final String value;

  static BookBy of(Object? v) =>
      BookBy.values.firstWhere((BookBy b) => b.value == v, orElse: () => both);
}

/// The clinic's visit-flow rules: `organizations.settings.visit`, written by `set_clinic_rules`.
class VisitSettings {
  const VisitSettings({
    this.diagnosis = DiagnosisRule.ask,
    this.askNextAppointment = true,
    this.bookBy = BookBy.both,
  });

  factory VisitSettings.fromMap(Map<String, dynamic>? m) {
    if (m == null) {
      return const VisitSettings();
    }
    return VisitSettings(
      diagnosis: DiagnosisRule.of(m['diagnosis']),
      askNextAppointment: m['ask_next_appointment'] != false,
      bookBy: BookBy.of(m['book_by']),
    );
  }

  final DiagnosisRule diagnosis;
  final bool askNextAppointment;
  final BookBy bookBy;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'diagnosis': diagnosis.value,
    'ask_next_appointment': askNextAppointment,
    'book_by': bookBy.value,
  };

  VisitSettings copyWith({DiagnosisRule? diagnosis, bool? askNextAppointment, BookBy? bookBy}) =>
      VisitSettings(
        diagnosis: diagnosis ?? this.diagnosis,
        askNextAppointment: askNextAppointment ?? this.askNextAppointment,
        bookBy: bookBy ?? this.bookBy,
      );

  @override
  bool operator ==(Object other) =>
      other is VisitSettings &&
      other.diagnosis == diagnosis &&
      other.askNextAppointment == askNextAppointment &&
      other.bookBy == bookBy;

  @override
  int get hashCode => Object.hash(diagnosis, askNextAppointment, bookBy);
}
