import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/audit_strings.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/policy_strings.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/strings/task_strings.dart';
import 'package:synapse/core/strings/tts_strings.dart';

/// Who may see an entry; the same permissions the Settings home checks.
enum SettingsSearchAccess { everyone, clinic, staff, review, audit, booking, expenses, tags, sites }

/// The anchors (option ids) on the settings pages. A page wraps the option in
/// `SettingsAnchor(id: SettingsAnchors.x, ...)`.
abstract class SettingsAnchors {
  static const String clinicIdle = 'clinic.idle';
  static const String clinicRegion = 'clinic.region';
  static const String clinicBooking = 'clinic.booking';
  static const String clinicWhenClosed = 'clinic.when_closed';
  static const String clinicNotHere = 'clinic.not_here';
  static const String clinicCallReminders = 'clinic.call_reminders';
  static const String clinicPatientMessages = 'clinic.patient_messages';
  static const String clinicWebReplies = 'clinic.web_replies';
  static const String clinicVisit = 'clinic.visit';
  static const String clinicFollowUp = 'clinic.follow_up';
  static const String clinicCalling = 'clinic.calling';
  static const String moneyBilling = 'money.billing';
  static const String moneyMethods = 'money.methods';
  static const String moneyRoles = 'money.roles';
  static const String moneyCash = 'money.cash';
  static const String moneyReceipts = 'money.receipts';
  static const String rulesCountry = 'patient_rules.country';
  static const String rulesIdCheck = 'patient_rules.id_check';
  static const String rulesDates = 'patient_rules.dates';
  static const String rulesLists = 'patient_rules.lists';
}

/// One thing the settings search can find: a page, or an option on a page.
class SettingsSearchEntry {
  const SettingsSearchEntry({
    required this.id,
    required this.route,
    required this.labelKey,
    this.anchor,
    this.trail = const <String>[],
    this.keywords = const <String>[],
    this.access = SettingsSearchAccess.everyone,
  });

  final String id;
  final String route;

  /// The option's own title (a translation key, so it is searched and shown in every language).
  final String labelKey;

  /// The option on the page to scroll to and light up; null for a whole page.
  final String? anchor;

  /// Where it lives, after "Settings": the translation keys of the pages above it.
  final List<String> trail;

  /// Other words people use for it, Egyptian and English. Search vocabulary, never shown.
  final List<String> keywords;
  final SettingsSearchAccess access;
}

/// Every settings page and option the search knows. Add a row here when a page or a section is
/// added to Settings (and wrap the section in a `SettingsAnchor`).
abstract class SettingsSearchIndex {
  static const String _clinic = SettingsStrings.clinic;
  static const String _money = MoneySettingsStrings.entry;
  static const String _rules = PatientsStrings.rulesEntry;

  static const List<SettingsSearchEntry> entries = <SettingsSearchEntry>[
    // Pages, in the order of the Settings home.
    SettingsSearchEntry(
      id: 'setup',
      route: AppRoutes.setup,
      labelKey: SetupStrings.menuEntry,
      access: SettingsSearchAccess.clinic,
      keywords: <String>['جهز عيادتك', 'تجهيز', 'إعداد', 'بداية', 'setup', 'wizard', 'start'],
    ),
    SettingsSearchEntry(
      id: 'setup_identity',
      route: '${AppRoutes.setup}?page=identity',
      labelKey: SetupStrings.pageIdentity,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>[
        'اسم العيادة',
        'تليفون العيادة',
        'نوع العيادة',
        'clinic name',
        'clinic kind',
      ],
    ),
    SettingsSearchEntry(
      id: 'setup_branches',
      route: '${AppRoutes.setup}?page=branches',
      labelKey: SetupStrings.pageBranches,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['فروع', 'فرع جديد', 'كود الفرع', 'branches', 'branch code'],
    ),
    SettingsSearchEntry(
      id: 'setup_specialties',
      route: '${AppRoutes.setup}?page=specialties',
      labelKey: SetupStrings.pageSpecialties,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['تخصصات', 'أقسام', 'تشخيصات', 'specialties', 'diagnoses'],
    ),
    SettingsSearchEntry(
      id: 'setup_prices',
      route: '${AppRoutes.setup}?page=prices',
      labelKey: SetupStrings.pagePrices,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['أسعار', 'سعر الكشف', 'prices', 'fees'],
    ),
    SettingsSearchEntry(
      id: 'setup_doctors',
      route: '${AppRoutes.setup}?page=doctors',
      labelKey: SetupStrings.pageDoctors,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['دكاترة', 'مواعيد الدكاترة', 'doctors', 'hours'],
    ),
    SettingsSearchEntry(
      id: 'setup_booking_style',
      route: '${AppRoutes.setup}?page=booking_style',
      labelKey: SetupStrings.pageStyle,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['طريقة الحجز', 'دور', 'فترات', 'booking style', 'queue'],
    ),
    SettingsSearchEntry(
      id: 'setup_money',
      route: '${AppRoutes.setup}?page=money',
      labelKey: SetupStrings.pageMoney,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['فلوس', 'وسائل الدفع', 'إنستاباي', 'فودافون كاش', 'payment methods'],
    ),
    SettingsSearchEntry(
      id: 'setup_staff',
      route: '${AppRoutes.setup}?page=staff',
      labelKey: SetupStrings.pageStaff,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['موظفين', 'استقبال', 'مساعد', 'staff', 'receptionist', 'room assistant'],
    ),
    SettingsSearchEntry(
      id: 'setup_finish',
      route: '${AppRoutes.setup}?page=finish',
      labelKey: SetupStrings.pageFinish,
      trail: <String>[SetupStrings.menuEntry],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['جاهز', 'تجربة', 'عيان وهمي', 'practice', 'ready'],
    ),
    SettingsSearchEntry(
      id: 'this_pc',
      route: AppRoutes.thisPc,
      labelKey: DevicesStrings.thisPcTitle,
      keywords: <String>[
        'جهاز',
        'كمبيوتر',
        'الكمبيوتر',
        'اسم الجهاز',
        'إصدار',
        'نسخة',
        'تسجيل خروج',
        'خروج',
        'device',
        'computer',
        'version',
        'sign out',
        'اللغة',
        'لغة',
        'عربي',
        'language',
        'english',
        'arabic',
        'حجم العرض',
        'حجم',
        'تكبير',
        'تصغير',
        'الخط كبير',
        'display size',
        'zoom',
        'text size',
        'too big',
      ],
    ),
    SettingsSearchEntry(
      id: 'licence',
      route: AppRoutes.settingsLicence,
      labelKey: LicenceStrings.pageEntry,
      keywords: <String>['رخصة', 'اشتراك', 'باقة', 'تجديد', 'license', 'subscription', 'plan'],
    ),
    SettingsSearchEntry(
      id: 'catalog',
      route: AppRoutes.catalog,
      labelKey: CatalogStrings.title,
      keywords: <String>[
        'خدمات',
        'أسعار',
        'سعر',
        'كشف',
        'تخصصات',
        'تخصص',
        'services',
        'prices',
        'specialties',
      ],
    ),
    SettingsSearchEntry(
      id: 'staff',
      route: AppRoutes.staff,
      labelKey: SettingsStrings.staff,
      access: SettingsSearchAccess.staff,
      keywords: <String>[
        'موظفين',
        'موظف',
        'مستخدمين',
        'دكاترة',
        'سكرتارية',
        'users',
        'employees',
        'team',
      ],
    ),
    SettingsSearchEntry(
      id: 'roles',
      route: AppRoutes.settingsRoles,
      labelKey: RolesStrings.rolesTitle,
      access: SettingsSearchAccess.staff,
      keywords: <String>[
        'صلاحيات',
        'صلاحية',
        'أدوار',
        'permissions',
        'access',
        // specs/011: who may record a doctor's absence ("Record doctor absence").
        'غياب الدكتور',
        'تسجيل غياب',
        'doctor absence',
      ],
    ),
    SettingsSearchEntry(
      id: 'audit',
      route: AppRoutes.settingsAudit,
      labelKey: AuditStrings.auditTitle,
      access: SettingsSearchAccess.audit,
      keywords: <String>['سجل', 'تتبع', 'مين غير', 'log', 'history'],
    ),
    SettingsSearchEntry(
      id: 'clinic',
      route: AppRoutes.clinicSettings,
      labelKey: _clinic,
      access: SettingsSearchAccess.clinic,
      keywords: <String>['عيادة', 'clinic'],
    ),
    SettingsSearchEntry(
      id: 'messages',
      route: AppRoutes.messagesSettings,
      labelKey: InboxStrings.settingsTitle,
      access: SettingsSearchAccess.clinic,
      keywords: <String>['رسائل', 'رسايل', 'واتساب', 'whatsapp', 'messages'],
    ),
    SettingsSearchEntry(
      id: 'sites',
      route: AppRoutes.sitesSettings,
      labelKey: SitesStrings.title,
      access: SettingsSearchAccess.sites,
      keywords: <String>['موقع', 'مواقع', 'صفحة', 'نشر', 'website', 'site', 'publish', 'landing'],
    ),
    SettingsSearchEntry(
      id: 'review',
      route: AppRoutes.review,
      labelKey: BillingStrings.reviewTitle,
      access: SettingsSearchAccess.review,
      keywords: <String>['مراجعة', 'موافقات', 'اعتماد', 'review', 'approvals'],
    ),
    SettingsSearchEntry(
      id: 'money',
      route: AppRoutes.moneySettings,
      labelKey: _money,
      access: SettingsSearchAccess.clinic,
      keywords: <String>['فلوس', 'حسابات', 'money', 'payments'],
    ),
    SettingsSearchEntry(
      id: 'booking_policies',
      route: AppRoutes.settingsBooking,
      labelKey: BookingPolicyStrings.bpTitle,
      access: SettingsSearchAccess.booking,
      keywords: <String>['حجز', 'مواعيد', 'ميعاد', 'سياسة', 'booking', 'appointments'],
    ),
    SettingsSearchEntry(
      id: 'policy',
      route: AppRoutes.settingsPolicy,
      labelKey: PolicyStrings.policyTitle,
      access: SettingsSearchAccess.clinic,
      keywords: <String>['موافقة', 'حدود', 'اعتماد', 'approval', 'limits'],
    ),
    SettingsSearchEntry(
      id: 'patient_rules',
      route: AppRoutes.patientRulesSettings,
      labelKey: _rules,
      access: SettingsSearchAccess.clinic,
      keywords: <String>['مرضى', 'مريض', 'patients'],
    ),
    SettingsSearchEntry(
      id: 'payers',
      route: AppRoutes.payersSettings,
      labelKey: PatientsStrings.payersEntry,
      access: SettingsSearchAccess.clinic,
      keywords: <String>['تأمين', 'شركات', 'تعاقدات', 'insurance', 'companies', 'contracts'],
    ),
    SettingsSearchEntry(
      id: 'tags',
      route: AppRoutes.tagsSettings,
      labelKey: TagStrings.title,
      access: SettingsSearchAccess.tags,
      keywords: <String>['وسوم', 'تاج', 'علامات', 'تصنيف', 'tags', 'labels', 'flags'],
    ),
    SettingsSearchEntry(
      id: 'temperature',
      route: AppRoutes.temperatureSettings,
      labelKey: InboxStrings.termsTemperature,
      access: SettingsSearchAccess.tags,
      keywords: <String>[
        'اهتمام',
        'حرارة',
        'interest',
        'جاهز',
        'مهتم',
        'هادي',
        'هادئ',
        'temperature',
        'ready',
        'interested',
        'quiet',
      ],
    ),
    SettingsSearchEntry(
      id: 'guided_steps',
      route: AppRoutes.guidedSteps,
      labelKey: GuideStrings.settingsTitle,
      keywords: <String>[
        'الخطوات',
        'خطوات',
        'إرشاد',
        'الخطوات الجاية',
        'guided steps',
        'next steps',
        'guide',
      ],
    ),

    // Settings › Clinic.
    SettingsSearchEntry(
      id: 'clinic.idle',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicIdle,
      labelKey: SettingsStrings.idleTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['قفل', 'قفل الشاشة', 'خمول', 'lock', 'idle', 'timeout'],
    ),
    SettingsSearchEntry(
      id: 'clinic.region',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicRegion,
      labelKey: SettingsStrings.regionTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>[
        'دولة',
        'توقيت',
        'منطقة زمنية',
        'عملة',
        'جنيه',
        'ساعة',
        '24 ساعة',
        'أول يوم في الأسبوع',
        'timezone',
        'currency',
        'country',
        'clock',
        'week',
      ],
    ),
    SettingsSearchEntry(
      id: 'clinic.booking',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicBooking,
      labelKey: SettingsStrings.bookingTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>[
        'حجز',
        'مواعيد',
        'دور',
        'تأجيل',
        'إلغاء',
        'أسباب',
        'appointments',
        'queue',
        'reasons',
        'cancel',
      ],
    ),
    SettingsSearchEntry(
      id: 'clinic.when_closed',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicWhenClosed,
      labelKey: SettingsStrings.whenClosedTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['مقفول', 'قفل الحجز', 'إجازة', 'closed', 'holiday'],
    ),
    SettingsSearchEntry(
      id: 'clinic.not_here',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicNotHere,
      labelKey: SettingsStrings.notHereTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['مش موجود', 'غايب', 'مجاش', 'غياب', 'absent', 'no-show', 'skip'],
    ),
    SettingsSearchEntry(
      id: 'clinic.patient_messages',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicPatientMessages,
      labelKey: SettingsStrings.patientMsgTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['واتساب', 'واتس', 'رسالة', 'رسائل', 'whatsapp', 'message', 'wa.me'],
    ),
    SettingsSearchEntry(
      id: 'clinic.web_replies',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicWebReplies,
      labelKey: SettingsStrings.webRepliesTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>[
        'طلب من الموقع',
        'تأكيد',
        'اعتذار',
        'website',
        'request',
        'confirm',
        'decline',
      ],
    ),
    SettingsSearchEntry(
      id: 'clinic.call_reminders',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicCallReminders,
      labelKey: TaskStrings.remTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['تذكير', 'تليفون', 'مكالمة', 'اتصال', 'reminder', 'phone call'],
    ),
    SettingsSearchEntry(
      id: 'clinic.visit',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicVisit,
      labelKey: SettingsStrings.visitTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['زيارة', 'كشف', 'دخول', 'visit', 'flow'],
    ),
    SettingsSearchEntry(
      id: 'clinic.follow_up',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicFollowUp,
      labelKey: SettingsStrings.followUpTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['استشارة', 'إعادة', 'متابعة', 'follow-up', 'revisit', 'consultation'],
    ),
    SettingsSearchEntry(
      id: 'clinic.calling',
      route: AppRoutes.clinicSettings,
      anchor: SettingsAnchors.clinicCalling,
      labelKey: SettingsStrings.callingTitle,
      trail: <String>[_clinic],
      access: SettingsSearchAccess.clinic,
      keywords: <String>[
        'صوت',
        'نداء',
        'مناداة',
        'ينادي',
        'سماعة',
        'شاشة',
        'تلفزيون',
        'voice',
        'sound',
        'announce',
        'call patients',
        'tv',
      ],
    ),
    SettingsSearchEntry(
      id: 'clinic.pronunciation',
      route: AppRoutes.pronunciation,
      labelKey: TtsStrings.pronTitle,
      trail: <String>[_clinic, SettingsStrings.callingTitle],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['نطق', 'أسماء', 'اسامي', 'صوت', 'pronunciation', 'names'],
    ),

    // Settings › Money and receipts.
    SettingsSearchEntry(
      id: 'money.billing',
      route: AppRoutes.moneySettings,
      anchor: SettingsAnchors.moneyBilling,
      labelKey: MoneySettingsStrings.sectionBilling,
      trail: <String>[_money],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['فواتير', 'فاتورة', 'تقريب', 'فلوس', 'billing', 'invoice', 'rounding'],
    ),
    SettingsSearchEntry(
      id: 'money.methods',
      route: AppRoutes.moneySettings,
      anchor: SettingsAnchors.moneyMethods,
      labelKey: MoneySettingsStrings.sectionMethods,
      trail: <String>[_money],
      access: SettingsSearchAccess.clinic,
      keywords: <String>[
        'كاش',
        'فيزا',
        'كارت',
        'إنستاباي',
        'فودافون كاش',
        'محفظة',
        'cash',
        'card',
        'wallet',
        'instapay',
      ],
    ),
    SettingsSearchEntry(
      id: 'money.roles',
      route: AppRoutes.moneySettings,
      anchor: SettingsAnchors.moneyRoles,
      labelKey: MoneySettingsStrings.sectionRoles,
      trail: <String>[_money],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['خصم', 'استرداد', 'مرتجع', 'إلغاء', 'discount', 'refund', 'void'],
    ),
    SettingsSearchEntry(
      id: 'money.cash',
      route: AppRoutes.moneySettings,
      anchor: SettingsAnchors.moneyCash,
      labelKey: CashStrings.setTitle,
      trail: <String>[_money],
      access: SettingsSearchAccess.clinic,
      keywords: <String>[
        'خزنة',
        'كاش',
        'درج',
        'فلوس',
        'يومية',
        'فتح اليوم',
        'قفل اليوم',
        'cash drawer',
        'till',
        'close day',
      ],
    ),
    SettingsSearchEntry(
      id: 'money.receipts',
      route: AppRoutes.moneySettings,
      anchor: SettingsAnchors.moneyReceipts,
      labelKey: MoneySettingsStrings.sectionReceipts,
      trail: <String>[_money],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['إيصال', 'وصل', 'طباعة', 'طابعة', 'لوجو', 'receipt', 'print', 'logo'],
    ),
    SettingsSearchEntry(
      id: 'expenses',
      route: AppRoutes.expenseSettings,
      labelKey: ExpenseStrings.settingsTitle,
      access: SettingsSearchAccess.expenses,
      keywords: <String>['مصروفات', 'بنود', 'مصاريف', 'expenses', 'categories'],
    ),
    SettingsSearchEntry(
      id: 'expenses.templates',
      route: AppRoutes.expenseSettings,
      labelKey: ExpenseStrings.templatesTitle,
      trail: <String>[ExpenseStrings.settingsTitle],
      access: SettingsSearchAccess.expenses,
      keywords: <String>['إيجار', 'مرتبات', 'فواتير', 'rent', 'salaries', 'bills', 'recurring'],
    ),
    SettingsSearchEntry(
      id: 'money.doctor_adjust',
      route: AppRoutes.moneySettings,
      labelKey: DoctorPayStrings.reasonsTitle,
      trail: <String>[_money],
      access: SettingsSearchAccess.clinic,
      keywords: <String>[
        'دكتور',
        'مكافأة',
        'جزاء',
        'تعديل',
        'doctor',
        'bonus',
        'penalty',
        'adjust',
      ],
    ),
    SettingsSearchEntry(
      id: 'money.cash_days',
      route: AppRoutes.cashDays,
      labelKey: CashStrings.daysTitle,
      trail: <String>[_money],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['يوميات', 'خزنة', 'كاش', 'أيام', 'cash days', 'history'],
    ),

    // Settings › Country & patient rules.
    SettingsSearchEntry(
      id: 'patient_rules.country',
      route: AppRoutes.patientRulesSettings,
      anchor: SettingsAnchors.rulesCountry,
      labelKey: PatientsStrings.rulesCountry,
      trail: <String>[_rules],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['دولة', 'country'],
    ),
    SettingsSearchEntry(
      id: 'patient_rules.id_check',
      route: AppRoutes.patientRulesSettings,
      anchor: SettingsAnchors.rulesIdCheck,
      labelKey: PatientsStrings.rulesIdCheck,
      trail: <String>[_rules],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['بطاقة', 'رقم قومي', 'هوية', 'national id', 'id card'],
    ),
    SettingsSearchEntry(
      id: 'patient_rules.adult_age',
      route: AppRoutes.patientRulesSettings,
      anchor: SettingsAnchors.rulesDates,
      labelKey: PatientsStrings.rulesAdultAge,
      trail: <String>[_rules],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['سن', 'عمر', 'أطفال', 'age', 'adult', 'child'],
    ),
    SettingsSearchEntry(
      id: 'patient_rules.payer_kinds',
      route: AppRoutes.patientRulesSettings,
      anchor: SettingsAnchors.rulesLists,
      labelKey: PatientsStrings.rulesPayerKinds,
      trail: <String>[_rules],
      access: SettingsSearchAccess.clinic,
      keywords: <String>['تأمين', 'جهة دفع', 'payer', 'insurance'],
    ),
  ];
}
