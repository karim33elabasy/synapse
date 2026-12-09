/// Route paths (contracts/ui-contract.md). Paths carry ids only, never names or phones.
abstract class AppRoutes {
  static const String root = '/';
  static const String patients = '/patients';
  static const String patientsNew = '/patients/new';
  static const String patientProfile = '/patients/:id';
  static const String comingSoon = '/coming-soon/:section';
  static const String gallery = '/dev/gallery';

  /// The gallery's speech test page (calling aloud).
  static const String speechTest = '/dev/speech-test';
  static const String welcome = '/welcome';
  static const String registerPc = '/welcome/register-pc';
  static const String practiceData = '/welcome/practice-data';
  static const String settings = '/settings';

  // Slice 003 (services, prices, doctors). Only the paths here; the screens come with their stories.
  static const String catalog = '/settings/catalog';
  static const String catalogSpecialties = '/settings/catalog/specialties';
  static const String priceEntry = '/settings/catalog/price-entry';
  static const String whatPrice = '/settings/catalog/what-price';
  static const String doctors = '/doctors';
  static const String doctorProfile = '/doctors/:id';

  /// One doctor absence and its affected patients (specs/011 US1).
  static const String doctorAbsence = '/doctors/absences/:id';

  // Slice 004 (booking and queue).
  static const String calendar = '/calendar';
  static const String queue = '/queue';

  /// The Queue tab on one doctor's line (from a Desk card).
  static String queueOf(String doctorId) =>
      Uri(path: queue, queryParameters: <String, String>{'doctor': doctorId}).toString();
  static const String setup = '/setup';

  // Slice 005 (visit, invoice and collection).
  static const String review = '/settings/review';
  static const String moneySettings = '/settings/money';

  // Slice 014 (clinic expenses).
  static const String expenseSettings = '/settings/expenses';

  // Slice 010 (the Desk).
  static const String desk = '/desk';
  static const String room = '/room';

  // Slice 006 (cash day).
  static const String cashDays = '/settings/cash-days';

  // Slice 015 (doctor pay): the Money tab and a doctor's statement (`?from&to`, `yyyy-MM-dd`).
  static const String money = '/money';
  static const String moneyDoctor = '/money/doctor/:id';

  static String moneyDoctorOf(String doctorId, {String? from, String? to}) {
    final Map<String, String> q = <String, String>{'from': ?from, 'to': ?to};
    final String path = '/money/doctor/$doctorId';
    return q.isEmpty ? path : Uri(path: path, queryParameters: q).toString();
  }

  // Slice 014 (clinic expenses).
  static const String expenses = '/expenses';
  static const String expensesMonth = '/expenses/month';

  /// Vendors and labs (accounts round): the list, and one vendor's statement.
  static const String vendors = '/expenses/vendors';
  static const String vendor = '/expenses/vendors/:id';
  static String vendorOf(String id) => '/expenses/vendors/$id';

  /// The expenses list filtered by category, month (`yyyy-MM`) and branch (from the month page).
  static String expensesOf({String? categoryId, String? month, String? branchId}) {
    final Map<String, String> q = <String, String>{
      'category': ?categoryId,
      'month': ?month,
      'branch': ?branchId,
    };
    return q.isEmpty ? expenses : Uri(path: expenses, queryParameters: q).toString();
  }

  // Slice 007 (roles, limits and approvals).
  static const String settingsRoles = '/settings/roles';

  /// Settings › Devices (review D item 19, devices.manage).
  static const String settingsDevices = '/settings/devices';
  static const String settingsRoleEdit = '/settings/roles/:id';
  static const String settingsAudit = '/settings/audit';
  static const String settingsPolicy = '/settings/policy';
  static const String settingsBooking = '/settings/booking';
  static const String approvals = '/approvals';

  // Slice 009 (full patient profile).
  static const String patientRulesSettings = '/settings/patient-rules';
  static const String payersSettings = '/settings/payers';

  // Slice 013 (guided steps).
  static const String guidedSteps = '/settings/guided-steps';

  // Slice 008 (licence states).
  static const String readOnly = '/read-only';
  static const String settingsLicence = '/settings/licence';

  /// Help and support: the Synapse team's contact details (migration 20270511010000_support_settings).
  static const String settingsSupport = '/settings/support';

  /// Settings › AI agent, Settings › Channels (Meta connect) and the Comments page (specs/028).
  static const String settingsAiAgent = '/settings/ai-agent';
  static const String settingsChannels = '/settings/channels';
  static const String comments = '/settings/comments';

  static String roleOf(String id) => '/settings/roles/$id';

  static String doctorOf(String id) => '/doctors/$id';

  /// The doctor's page opened on Working hours (the week).
  static String doctorHoursOf(String id) => '/doctors/$id?tab=hours';

  /// One doctor's pay arrangement (specs/015 US1).
  static const String doctorPay = '/settings/doctors/:id/pay';

  static String doctorPayOf(String id) => '/settings/doctors/$id/pay';

  static String doctorAbsenceOf(String absenceId, {bool calls = false}) =>
      '/doctors/absences/$absenceId${calls ? '?calls=1' : ''}';
  static const String thisPc = '/settings/this-pc';

  /// Listen to and fix how names are said by the announcer (this PC).
  static const String pronunciation = '/settings/pronunciation';
  static const String staff = '/settings/staff';
  static const String clinicSettings = '/settings/clinic';

  /// Settings › Messages: the WhatsApp connection, the reply limits and my own notices (specs/016).
  static const String messagesSettings = '/settings/messages';

  /// Settings › Websites: the clinic's website, its address, languages, Preview, Publish and versions (specs/024).
  static const String sitesSettings = '/settings/sites';
  static const String tagsSettings = '/settings/tags';
  static const String temperatureSettings = '/settings/temperature';

  /// Settings › Messaging rules (specs/017 T031): quiet hours, weekly limits, test numbers, the emergency stop.
  static const String messagingRules = '/settings/messaging-rules';

  /// Settings › Ads (specs/018 T016): the ad account's state and the owner's "Send outcomes to Meta" switch.
  static const String adsSettings = '/settings/ads';

  /// Staff tasks and daily routines (tasks.manage).
  static const String tasks = '/tasks';
  static const String syncAttention = '/sync/attention';

  /// "My panel": the member's own details, language, gender, PIN and password.
  static const String myPanel = '/me';

  static String patient(String id) => '/patients/$id';

  /// The root of a merged file, remembering the code the user opened.
  static String patientFromMerged(String rootId, String fromCode) => Uri(
    path: '/patients/$rootId',
    queryParameters: <String, String>{'from': fromCode},
  ).toString();
  // Slice 015 (reports).
  /// The Reports tab: today's summary and the report list.
  static const String reports = '/reports';

  /// Reports › From ad to cash (specs/018): `reports.money_ads` only. Matched before [reportPage].
  static const String adToCash = '/reports/ad-to-cash';

  /// The Growth section (specs/019): reports.growth; the earned detail and weekly reports also need
  /// reports.money_ads. Matched before [reportPage].
  static const String growth = '/reports/growth';
  static const String growthEarned = '/reports/growth/earned';
  static const String growthFunnel = '/reports/growth/funnel';
  static const String growthFlows = '/reports/growth/flows';
  static const String growthWeekly = '/reports/growth/weekly';
  static const String growthWeekPage = '/reports/growth/weekly/:week';
  static String growthWeek(String week) => '/reports/growth/weekly/$week';

  /// Reports › Money at a glance and Visits not invoiced (accounts round 2). Matched before [reportPage].
  static const String moneyGlance = '/reports/money';
  static const String notInvoiced = '/reports/not-invoiced';
  static const String instalmentsDue = '/reports/instalments';

  /// Visits not invoiced from [from] to [to] (`yyyy-MM-dd`), of [branchId] when given.
  static String notInvoicedOf({String? from, String? to, String? branchId}) {
    final Map<String, String> q = <String, String>{'from': ?from, 'to': ?to, 'branch': ?branchId};
    return q.isEmpty ? notInvoiced : Uri(path: notInvoiced, queryParameters: q).toString();
  }

  /// One report (`daily_summary`, `income`, …).
  static const String reportPage = '/reports/:id';

  /// Report [id], opened on [day] (`yyyy-MM-dd`), or from [day] to [to], and [branchId] when given.
  static String reportOf(String id, {String? day, String? to, String? branchId}) {
    final Map<String, String> q = <String, String>{'day': ?day, 'to': ?to, 'branch': ?branchId};
    return q.isEmpty ? '/reports/$id' : Uri(path: '/reports/$id', queryParameters: q).toString();
  }

  // Slice 016 (the Inbox).
  static const String inbox = '/inbox';
  static const String inboxConversation = '/inbox/:conversationId';

  /// One conversation of the Inbox (ids only, never a number or a name).
  static String inboxOf(String conversationId) => '/inbox/$conversationId';

  /// Automation (specs/017): `/automation` opens the Flows tab; each tab is in the URL.
  static const String automation = '/automation';
  static const String automationFlows = '/automation/flows';
  static const String automationRules = '/automation/rules';
  static const String automationMessages = '/automation/messages';
  static const String automationNextSteps = '/automation/next-steps';
  static const String automationPresets = '/automation/presets';
  static const String automationFlowPattern = '/automation/flows/:flowId';
  static const String automationFlowNumbersPattern = '/automation/flows/:flowId/numbers';

  /// A flow's editor, and its screen of numbers.
  /// The Rules tab with a new rule open on [eventKey] and its service or diagnosis [itemId] (Next steps' **Link to
  /// a flow**).
  static String automationRuleFor(String eventKey, String itemId) => Uri(
    path: automationRules,
    queryParameters: <String, String>{'event': eventKey, 'item': itemId},
  ).toString();

  static String automationFlow(String flowId) => '/automation/flows/$flowId';

  static String automationFlowNumbers(String flowId) => '/automation/flows/$flowId/numbers';

  static String soon(String section) => '/coming-soon/$section';

  static const List<String> soonSections = <String>[];
}
