import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/time_strings.dart';

/// A sentence with a count in it, in the plural form the language needs (English one / other; Arabic zero,
/// one, two, few, many, other). The count is the first `{}`; [args] lists every `{}` when there are more.
/// Where no translations are loaded (a widget test without them) it returns the key, as `tr()` does.
extension CountedText on String {
  String counted(num n, {List<String>? args}) {
    try {
      return plural(this, n, args: args);
    } on Error {
      return this;
    }
  }
}

/// How a plural key reads its arguments: [count] is the index of the argument whose number picks the plural
/// form (null: the sentence has no plural of its own); [units] are arguments that are a time unit ("5 days")
/// and are written in the language's words by [TimeStrings] before they go into the sentence.
class CountedKey {
  const CountedKey({this.count, this.units = const <int, String>{}});

  final int? count;
  final Map<int, String> units;
}

/// The keys whose text is a plural entry or has a time unit inside, for the places that hold a key and its
/// arguments apart (a failure, a bell entry, a report line) and translate later: see [trCounted].
const Map<String, CountedKey> kCountedKeys = <String, CountedKey>{
  'auth.errors.wrong_pin': CountedKey(count: 0),
  'auth.errors.waiting_changes': CountedKey(count: 0),
  'auth.errors.sign_in_wait_seconds': CountedKey(units: <int, String>{0: TimeStrings.unitSecond}),
  'auth.errors.sign_in_wait_minutes': CountedKey(units: <int, String>{0: TimeStrings.unitMinute}),
  'auth.errors.sign_in_locked': CountedKey(units: <int, String>{0: TimeStrings.unitMinute}),
  'auth.errors.pin_wait': CountedKey(units: <int, String>{0: TimeStrings.unitSecond}),
  'auth.pin.choose_intro': CountedKey(count: 0),
  'auth.pin.progress': CountedKey(count: 1),
  'staff.own_perms.differs': CountedKey(count: 0),
  'settings.calling.too_long': CountedKey(count: 0),
  'settings.calling.hide_sec': CountedKey(count: 0),
  'sync.clear.body': CountedKey(count: 0),
  'catalog.prices.all_set': CountedKey(count: 0),
  'catalog.specialties.group_services': CountedKey(count: 1),
  'catalog.specialties.group_diagnoses': CountedKey(count: 1),
  'catalog.specialties.used_one': CountedKey(count: 1),
  'catalog.specialties.kept_for_doctors': CountedKey(count: 1),
  'doctors.follow_up.explain_auto': CountedKey(units: <int, String>{1: TimeStrings.unitDay}),
  'doctors.absence.day_count': CountedKey(count: 1),
  'booking.advice.no_follow_ups': CountedKey(units: <int, String>{2: TimeStrings.unitDay}),
  'booking.advice.within': CountedKey(units: <int, String>{2: TimeStrings.unitDay}),
  'booking.advice.ended': CountedKey(units: <int, String>{2: TimeStrings.unitDay}),
  'booking.advice.doctor_gave_none': CountedKey(units: <int, String>{2: TimeStrings.unitDay}),
  'booking.advice.free_used_up': CountedKey(units: <int, String>{2: TimeStrings.unitDay}),
  'setup.banner_text': CountedKey(count: 1),
  'setup.pages.doctors.hours_missing': CountedKey(count: 0),
  'setup.pages.prices.missing': CountedKey(count: 0),
  'billing.old_dues.many': CountedKey(count: 1),
  'billing.follow_up.auto_reduced': CountedKey(count: 0),
  'billing.follow_up.auto_full': CountedKey(count: 0),
  'visits.record.fu_auto_free': CountedKey(count: 0),
  'cash.unassigned_note': CountedKey(count: 0),
  'approvals.wrong_pin': CountedKey(count: 0),
  'desk.do_now.confirm_tomorrow': CountedKey(count: 0),
  'desk.do_now.absence_decide': CountedKey(count: 0),
  'desk.do_now.absence_calls': CountedKey(count: 0),
  'desk.do_now.review_old': CountedKey(count: 0, units: <int, String>{1: TimeStrings.unitDay}),
  'guide.steps.calls_waiting': CountedKey(count: 0),
  'guide.steps.patients_waiting': CountedKey(count: 0),
  'guide.steps.visits_not_collected': CountedKey(count: 0),
  'guide.steps.call_doctor': CountedKey(units: <int, String>{1: TimeStrings.unitMinute}),
  'guide.steps.open_sync_issues': CountedKey(count: 0),
  'guide.steps.check_internet': CountedKey(units: <int, String>{0: TimeStrings.unitHour}),
  'guide.steps.renew_licence': CountedKey(units: <int, String>{0: TimeStrings.unitDay}),
  'guide.settings.range_min': CountedKey(count: 1),
  'guide.settings.range_h': CountedKey(count: 1),
  'expenses.quick.problem.paid_to': CountedKey(count: 0),
  'expenses.quick.problem.note': CountedKey(count: 0),
  'expenses.quick.problem.reference': CountedKey(count: 0),
  'expenses.quick.problem.tax_no': CountedKey(count: 0),
  'doctor_pay.slip.instalments': CountedKey(count: 0),
  'doctor_pay.backfill.apply': CountedKey(count: 0),
  'doctor_pay.backfill.found': CountedKey(count: 0),
  'doctor_pay.backfill.done': CountedKey(count: 0),
  'doctor_pay.preview.checkups': CountedKey(count: 0),
  'doctor_pay.preview.fixed': CountedKey(count: 0),
  'doctor_pay.kind.month': CountedKey(count: 1),
  'reports.rows_count': CountedKey(count: 0),
  'inbox.filters.active': CountedKey(count: 0),
  'automation.messages.used_by': CountedKey(count: 0),
  'automation.messages.buttons_full': CountedKey(count: 0),
  'automation.messages.button_text_help': CountedKey(count: 0),
  'automation.flows.delete_step_lanes': CountedKey(count: 0),
  'automation.flows.sum_for_days': CountedKey(count: 1),
  'automation.flows.in_count': CountedKey(count: 0),
  'automation.presets.applied_unmatched': CountedKey(count: 0),
  'adcash.manage.insights.leak_not_booked': CountedKey(count: 1),
  'adcash.manage.advice.leads_not_booking': CountedKey(count: 2),
  'adcash.manage.advice.no_shows': CountedKey(count: 2),
  'growth.tile.planned_no_item': CountedKey(count: 0),
  'growth.delta.vs_before': CountedKey(count: 0),
  'growth.alert.ad_no_result': CountedKey(count: 1),
  'growth.alert.late_one': CountedKey(count: 0),
  'growth.alert.noshow': CountedKey(units: <int, String>{1: TimeStrings.unitDay}),
  'growth.alert.tracking_stale': CountedKey(count: 0),
  'growth.sugg.turn_on_race': CountedKey(count: 0, units: <int, String>{1: TimeStrings.unitDay}),
  'growth.sugg.call_ready': CountedKey(count: 0, units: <int, String>{1: TimeStrings.unitHour}),
  'growth.sugg.plan_not_done': CountedKey(count: 0, units: <int, String>{1: TimeStrings.unitDay}),
  'growth.sugg.change_message': CountedKey(count: 0),
  'growth.sugg.old_balances': CountedKey(count: 0, units: <int, String>{1: TimeStrings.unitDay}),
  'growth.roas.more': CountedKey(count: 0),
  'sites.qr_scans': CountedKey(count: 0),
  'sites.hint_add_booking': CountedKey(count: 0),
  'app_gate.pending.version': CountedKey(count: 0),
  'app_gate.pending.offline': CountedKey(count: 0),
  'app_gate.pending.install': CountedKey(count: 0),
  'money_glance.held_desc': CountedKey(count: 0),
  'money_glance.leak.unassigned_desc': CountedKey(count: 0),
  'plans.progress': CountedKey(count: 1),
  'room.age': CountedKey(count: 0),
  'setup_branches.err_limit': CountedKey(count: 0),
  'patients.timeline.t_messages_replies': CountedKey(count: 0),
  'patients.card.nba_book_next_step': CountedKey(count: 0),
  'sync.records_count': CountedKey(count: 0),
  'catalog.specialties.turned_off': CountedKey(count: 0),
  'setup.pages.staff.count': CountedKey(count: 0),
  'setup.missing.destinations': CountedKey(count: 0),
  'desk.do_now.review': CountedKey(count: 0),
  'inbox.manual.left_today': CountedKey(count: 0),
  'inbox.notice.many': CountedKey(count: 0),
  'automation.flows.version_live': CountedKey(count: 1),
  'adcash.also_touched': CountedKey(count: 0),
  'adcash.manage.advice.weak_tracking': CountedKey(count: 1),
  'adcash.manage.leads.synced': CountedKey(count: 0),
  'growth.calls.ask': CountedKey(count: 0),
  'growth.calls.made': CountedKey(count: 0),
  'growth.weekly.late': CountedKey(count: 0),
  'growth.sugg.answer_faster': CountedKey(count: 0),
  'growth.sugg.recall_not_booked': CountedKey(count: 0),
  'growth.sugg.service_no_next_step': CountedKey(count: 0),
  'growth.alert.late': CountedKey(count: 1),
  'doctor_pay.orders.send': CountedKey(count: 0),
  'roles.delete_move': CountedKey(count: 0),
  'automation.flows.sum_branch_all': CountedKey(count: 0),
  'automation.flows.sum_branch_any': CountedKey(count: 0),
};

/// `key.tr(args: args)` for any key: a plural key picks its form from the number in the argument [CountedKey]
/// names, and a time-unit argument is turned into words ("2 days" / "يومين").
String trCounted(String key, List<String> args) {
  final CountedKey? spec = kCountedKeys[key];
  if (spec == null) {
    return key.tr(args: args);
  }
  final List<String> a = List<String>.of(args);
  spec.units.forEach((int i, String unit) {
    if (i < a.length) {
      a[i] = unit.counted(num.tryParse(a[i]) ?? 0);
    }
  });
  final int? at = spec.count;
  if (at == null || at >= a.length) {
    return key.tr(args: a);
  }
  return key.counted(num.tryParse(args[at]) ?? 0, args: a);
}
