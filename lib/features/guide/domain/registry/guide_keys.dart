import 'package:synapse/features/desk/domain/do_now.dart';

/// The fixed vocabulary `assets/guide/flows.json` is written in (specs/013 research R1). A flow made
/// only of these keys needs no Dart change; a new kind of fact needs one new key here and its body in
/// `guide_triggers.dart` / `guide_conditions.dart`.
abstract class GuideKeys {
  static const String manual = 'manual';

  static const Set<String> subjectKinds = <String>{
    'ticket', 'appointment', 'visit', 'cash_day', 'absence', 'member_day', 'practice', 'item', //
  };

  /// Triggers yield the subjects a flow shows a card for.
  static const String ticketsArrived = 'tickets_arrived_today';
  static const String ticketsLeft = 'tickets_left_doctor';
  static const String absencesOpen = 'absences_open';
  static const String dayStart = 'day_start';
  static const String shiftTakeover = 'shift_takeover';
  static const String dayEnd = 'day_end';
  static const String pcOffline = 'pc_offline';
  static const String licenceEnding = 'licence_ending';
  static const String syncSetAside = 'sync_set_aside';
  static const String doctorLate = 'doctor_late';
  static const String practice = 'practice';

  /// Monthly bills whose day has come and that were not recorded this month (specs/014 US4).
  static const String expensesDue = 'expense_templates_due';

  /// Active doctors with no pay arrangement (specs/015 T023).
  static const String doctorsWithoutPlan = 'doctors_without_plan';

  /// `attention:<DoNowKind.value>`: one subject per item of the desk's attention list.
  static const String attentionPrefix = 'attention:';

  static const Set<String> _triggers = <String>{
    ticketsArrived,
    ticketsLeft,
    absencesOpen,
    dayStart,
    shiftTakeover,
    dayEnd,
    pcOffline,
    licenceEnding, //
    syncSetAside, doctorLate, practice, expensesDue,
    doctorsWithoutPlan,
  };

  static bool isTrigger(String k) =>
      _triggers.contains(k) ||
      (k.startsWith(attentionPrefix) &&
          DoNowKind.values.any((DoNowKind d) => d.value == k.substring(attentionPrefix.length)));

  /// Conditions: true means the step is done.
  static const Set<String> conditions = <String>{
    manual,
    'ticket_fee_paid', 'ticket_in_room', 'profile_complete', //
    'visit_recorded', 'visit_collected', 'next_visit_booked', //
    'absence_all_decided', 'absence_all_called', //
    'cash_day_open', 'calls_done', //
    'no_patients_waiting', 'all_visits_collected', 'cash_day_closed', //
    'attention_cleared', 'pc_online', 'licence_renewed', 'sync_issue_resolved', 'doctor_in', //
    'practice_registered',
    'practice_booked',
    'practice_checked_in',
    'practice_called',
    'practice_visit', //
    'practice_paid', 'practice_ended', //
    'expense_recorded_this_month',
    'doctors_paid',
    'every_doctor_has_plan',
  };

  static bool isCondition(String k) => conditions.contains(k);

  /// Applies-when: false hides the step for that subject.
  static const Set<String> appliesWhen = <String>{
    'fee_on_arrival', 'follow_up_offered', 'reception_records', 'needs_completion', 'has_calls', //
    'patients_waiting', 'visits_unpaid', //
    'doctor_pay_used',
  };

  /// What a step's button opens.
  static const Set<String> actions = <String>{
    'tick', 'open_file', 'complete_profile', 'collect', 'checkout', 'record_visit', 'book_next', //
    'send_to_cashier',
    'open_queue',
    'open_day',
    'close_day',
    'open_absence',
    'open_calls',
    'open_calls_list', //
    'attention',
    'open_sync_issues',
    'open_licence',
    'call_doctor',
    'practice_new_patient',
    'practice_book', //
    'practice_queue', 'practice_desk', 'practice_collect', 'start_for_real', //
    'record_expense',
    'pay_doctors',
    'open_doctor_pay',
  };

  /// Named values a text can show.
  static const Set<String> args = <String>{
    'patient',
    'doctor',
    'ticket_no',
    'amount',
    'count',
    'calls',
    'unpaid',
    'name',
    'hours',
    'days',
    'minutes', //
  };
}
