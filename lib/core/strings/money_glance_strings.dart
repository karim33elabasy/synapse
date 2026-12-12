/// Keys for the owner's money view (`money_glance.*`) and the "Visits not invoiced" list
/// (`not_invoiced.*`), accounts round 2. `{}` takes one value.
abstract class MoneyGlanceStrings {
  static const String title = 'money_glance.title';
  static const String help = 'money_glance.help';
  static const String listHint = 'money_glance.list_hint';
  static const String back = 'money_glance.back';
  static const String period = 'money_glance.period';
  static const String periodHelp = 'money_glance.period_help';
  static const String branch = 'money_glance.branch';
  static const String branchHelp = 'money_glance.branch_help';
  static const String allBranches = 'money_glance.all_branches';
  static const String collected = 'money_glance.collected';
  static const String collectedHelp = 'money_glance.collected_help';
  static const String billed = 'money_glance.billed';
  static const String billedHelp = 'money_glance.billed_help';
  static const String outstanding = 'money_glance.outstanding';
  static const String outstandingHelp = 'money_glance.outstanding_help';
  static const String expenses = 'money_glance.expenses';
  static const String expensesHelp = 'money_glance.expenses_help';
  static const String doctors = 'money_glance.doctors';
  static const String doctorsHelp = 'money_glance.doctors_help';
  static const String net = 'money_glance.net';
  static const String netHelp = 'money_glance.net_help';
  static const String vendors = 'money_glance.vendors';
  static const String vendorsHelp = 'money_glance.vendors_help';
  static const String byDoctor = 'money_glance.by_doctor';
  static const String byDoctorHelp = 'money_glance.by_doctor_help';
  static const String byService = 'money_glance.by_service';
  static const String noDoctor = 'money_glance.no_doctor';
  static const String noService = 'money_glance.no_service';
  static const String nothing = 'money_glance.nothing';
  static const String leaks = 'money_glance.leaks';
  static const String leaksHelp = 'money_glance.leaks_help';
  static const String leaksNone = 'money_glance.leaks_none';
  static const String unpaid = 'money_glance.unpaid';
  static const String unpaidDesc = 'money_glance.unpaid_desc';
  static const String since = 'money_glance.since';
  static const String collect = 'money_glance.collect';
  static const String collectHelp = 'money_glance.collect_help';
  static const String seeDebts = 'money_glance.see_debts';
  static const String notInvoiced = 'money_glance.not_invoiced';
  static const String notInvoicedDesc = 'money_glance.not_invoiced_desc';
  static const String openList = 'money_glance.open_list';
  static const String held = 'money_glance.held';
  static const String heldDesc = 'money_glance.held_desc';
  static const String unassigned = 'money_glance.leak.unassigned';
  static const String unassignedDesc = 'money_glance.leak.unassigned_desc';
  static const String openReview = 'money_glance.open_review';
  static const String cash = 'money_glance.cash';
  static const String cashDesc = 'money_glance.cash_desc';
  static const String openCash = 'money_glance.open_cash';
  static const String more = 'money_glance.more';
  static const String failed = 'money_glance.failed';
  static const String retry = 'money_glance.retry';
}

abstract class NotInvoicedStrings {
  static const String title = 'not_invoiced.title';
  static const String help = 'not_invoiced.help';
  static const String colDay = 'not_invoiced.col_day';
  static const String colPatient = 'not_invoiced.col_patient';
  static const String colDoctor = 'not_invoiced.col_doctor';
  static const String colState = 'not_invoiced.col_state';
  static const String colExpected = 'not_invoiced.col_expected';
  static const String notRecorded = 'not_invoiced.not_recorded';
  static const String recorded = 'not_invoiced.recorded';
  static const String bill = 'not_invoiced.bill';
  static const String billHelp = 'not_invoiced.bill_help';
  static const String emptyTitle = 'not_invoiced.empty_title';
  static const String emptyBody = 'not_invoiced.empty_body';
  static const String total = 'not_invoiced.total';
  static const String range = 'not_invoiced.range';
  static const String rangeHelp = 'not_invoiced.range_help';
  static const String notAllowed = 'not_invoiced.not_allowed';
}
