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
  static const String dxSearch = 'visits.record.dx_search';
  static const String dxAdd = 'visits.record.dx_add';
  static const String dxAll = 'visits.record.dx_all';
  static const String dxNotes = 'visits.record.dx_notes';
  static const String dxNotesHint = 'visits.record.dx_notes_hint';
  static const String dxAskWarn = 'visits.record.dx_ask';
  static const String dxRequired = 'visits.record.dx_required';
  static const String fuTitle = 'visits.record.fu_title';
  static const String fuQuestion = 'visits.record.fu_question';
  static const String fuNo = 'visits.record.fu_no';
  static const String fuFree = 'visits.record.fu_free';
  static const String fuPaid = 'visits.record.fu_paid';
  static const String fuWithin = 'visits.record.fu_within';
  static const String fuAutoFree = 'visits.record.fu_auto_free';
  static const String fuAutoPaid = 'visits.record.fu_auto_paid';
  static const String fuIsFollowUp = 'visits.record.fu_is_follow_up';
  static const String bookNext = 'visits.record.book_next';
  static const String saveVisit = 'visits.record.save_visit';
  static const String profileDiagnoses = 'visits.profile.diagnoses';
  static const String slipAlerts = 'visits.slip.alerts';
  static const String dxSearchHelp = 'visits.help.dx_search';
  static const String dxNotesHelp = 'visits.help.dx_notes';
  static const String fuWithinHelp = 'visits.help.fu_within';
  static const String siteHelp = 'visits.help.site';
}
