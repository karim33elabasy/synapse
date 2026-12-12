import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';

/// The follow-up board (specs/031): where revenue leaks between first message and finished treatment, each as a
/// one-tap list of the patients screen (with its bulk actions: enter into a flow, call list).
enum FollowUpList {
  /// Wrote or called in the last two weeks, nothing booked.
  leadsNotBooked(PatientsStrings.fuLeadsNotBooked),

  /// Leads older than two weeks who never booked.
  goneQuiet(PatientsStrings.fuGoneQuiet),

  /// Missed a booking and has nothing booked since.
  noShows(PatientsStrings.fuNoShows),

  /// A plan was proposed and not answered.
  examinedNotStarted(PatientsStrings.fuExaminedNotStarted),

  /// An accepted plan with steps left and nothing booked.
  plansNotFinished(PatientsStrings.fuPlansNotFinished),

  /// Came before, not seen for six months, nothing booked.
  recallDue(PatientsStrings.fuRecallDue);

  const FollowUpList(this.nameKey);

  final String nameKey;

  static const int quietDays = 14;
  static const int recallMonths = 6;

  /// The list's filter on [today] (a business day).
  PatientFilter filter(DateTime today) {
    final DateTime cut = DateTime.utc(today.year, today.month, today.day - quietDays);
    const Set<PersonStage> leads = <PersonStage>{PersonStage.newLead, PersonStage.contacted};
    return switch (this) {
      leadsNotBooked => PatientFilter(
        stages: leads,
        booking: BookingFilter.noUpcoming,
        registeredFrom: cut,
      ),
      goneQuiet => PatientFilter(
        stages: leads,
        booking: BookingFilter.noUpcoming,
        registeredTo: cut,
      ),
      noShows => const PatientFilter(minNoShows: 1, booking: BookingFilter.noUpcoming),
      examinedNotStarted => const PatientFilter(plan: PlanFilter.proposed),
      plansNotFinished => const PatientFilter(
        plan: PlanFilter.unfinished,
        booking: BookingFilter.noUpcoming,
      ),
      recallDue => const PatientFilter(
        stages: <PersonStage>{PersonStage.patient, PersonStage.dormant},
        notSeenMonths: recallMonths,
        booking: BookingFilter.noUpcoming,
      ),
    };
  }

  /// The list [filter] stands for on [today]; null for any other filter.
  static FollowUpList? of(PatientFilter filter, DateTime today) {
    for (final FollowUpList l in values) {
      if (l.filter(today) == filter) {
        return l;
      }
    }
    return null;
  }
}
