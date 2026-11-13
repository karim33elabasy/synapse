/// Keys for recording a visit, the visit slip, diagnoses (`visits.*`). Placeholders: `{}` takes one value.
abstract class VisitStrings {
  static const String diagnosesTitle = 'visits.record.diagnoses';
  static const String siteLabel = 'visits.record.site';
  static const String siteHint = 'visits.record.site_hint';
  static const String slipTitle = 'visits.slip.title';
  static const String slipServices = 'visits.slip.services';
  static const String slipDiagnoses = 'visits.slip.diagnoses';
  static const String slipNotes = 'visits.slip.notes';
  static const String slipDoctor = 'visits.slip.doctor';
  static const String slipTicket = 'visits.slip.ticket';
  static const String printSlip = 'visits.slip.print';
}
