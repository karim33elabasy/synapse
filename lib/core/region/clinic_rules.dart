import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/call_reminders.dart';
import 'package:synapse/core/region/call_settings.dart';
import 'package:synapse/core/region/not_here_rule.dart';
import 'package:synapse/core/region/patient_rules.dart';
import 'package:synapse/core/region/region_defaults.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/region/web_replies.dart';
import 'package:synapse/core/region/when_closed.dart';

/// A move or cancel reason (research R6). Starting codes are translated by glossary key; owner
/// codes start with `c_` and carry their own text per language.
class Reason {
  const Reason({required this.code, this.text = const <String, String>{}, this.hidden = false});

  final String code;
  final Map<String, String> text;
  final bool hidden;

  bool get isCustom => code.startsWith('c_');

  /// The words to show: the owner's own text, else null (the caller translates the glossary key
  /// `booking.reasons.<list>.<code>`).
  String? textFor(String lang) => isCustom ? (text[lang] ?? text['en'] ?? text['ar']) : null;

  Map<String, dynamic> toMap() => <String, dynamic>{
    'code': code,
    if (text.isNotEmpty) 'text': text,
    if (hidden) 'hidden': true,
  };

  static Reason? fromMap(Object? m) {
    if (m is! Map || m['code'] is! String) {
      return null;
    }
    final Object? t = m['text'];
    return Reason(
      code: m['code'] as String,
      text: t is Map
          ? <String, String>{
              for (final MapEntry<dynamic, dynamic> e in t.entries)
                if (e.value is String) '${e.key}': e.value as String,
            }
          : const <String, String>{},
      hidden: m['hidden'] == true,
    );
  }
}

/// The clinic's own rules (specs/004 data-model §1), read from `organizations.settings`, `timezone`
/// and `currency`.
class ClinicRules {
  const ClinicRules({
    this.country = 'EG',
    this.timezone = 'Africa/Cairo',
    this.weekStart = DateTime.saturday,
    this.currency = 'EGP',
    this.use24h = false,
    this.booking = const BookingSettings(),
    this.visit = const VisitSettings(),
    this.approval = const ApprovalPolicy(),
    this.patients = const PatientRules(),
    this.calling = const CallSettings(),
    this.dayChangeHour = 4,
    this.moveReasons = defaultMoveReasons,
    this.cancelReasons = defaultCancelReasons,
    this.discountReasons = defaultDiscountReasons,
    this.voidReasons = defaultVoidReasons,
    this.refundReasons = defaultRefundReasons,
    this.expenseReverseReasons = defaultExpenseReverseReasons,
    this.doctorAdjustReasons = defaultDoctorAdjustReasons,
    this.callReminders = const <CallReminder>[],
    this.whenClosed = WhenClosed.recommended,
    this.notHereAfter = NotHereRule.recommended,
    this.patientWhatsapp,
    this.webReplies = const WebReplies(),
  });

  factory ClinicRules.fromSettings(
    Map<String, dynamic> settings, {
    String? timezone,
    String? currency,
  }) {
    final Object? c = settings['country'];
    final String country = c is String && c.length == 2 ? c.toUpperCase() : 'EG';
    final RegionPreset preset = RegionDefaults.forCountry(country);
    final Object? ws = settings['week_start'];
    final Object? booking = settings['booking'];
    final Object? reasons = settings['reasons'];
    final Object? visit = settings['visit'];
    final Object? approval = settings['approval'];
    final Object? patients = settings['patients'];
    final Object? cash = settings['cash'];
    final Object? calling = settings['calling'];
    final Object? dch = cash is Map ? cash['day_change_hour'] : null;
    return ClinicRules(
      country: country,
      timezone: (timezone != null && timezone.isNotEmpty) ? timezone : preset.timezone,
      weekStart: ws is num && ws >= 1 && ws <= 7 ? ws.toInt() : preset.weekStart,
      currency: (currency != null && currency.isNotEmpty) ? currency : preset.currency,
      use24h: settings['clock'] == '24h',
      booking: BookingSettings.fromMap(booking is Map ? Map<String, dynamic>.from(booking) : null),
      visit: VisitSettings.fromMap(visit is Map ? Map<String, dynamic>.from(visit) : null),
      approval: ApprovalPolicy.fromJson(
        approval is Map ? Map<String, dynamic>.from(approval) : null,
      ),
      patients: PatientRules.fromMap(
        patients is Map ? Map<String, dynamic>.from(patients) : null,
        country: country,
      ),
      calling: CallSettings.fromMap(calling is Map ? Map<String, dynamic>.from(calling) : null),
      dayChangeHour: dch is num ? dch.toInt().clamp(0, 6) : 4,
      moveReasons: _list(reasons, 'move') ?? defaultMoveReasons,
      cancelReasons: _list(reasons, 'cancel') ?? defaultCancelReasons,
      discountReasons: _list(reasons, 'discount') ?? defaultDiscountReasons,
      voidReasons: _list(reasons, 'void') ?? defaultVoidReasons,
      refundReasons: _list(reasons, 'refund') ?? defaultRefundReasons,
      expenseReverseReasons: _list(reasons, 'expense_reverse') ?? defaultExpenseReverseReasons,
      doctorAdjustReasons: _list(reasons, 'doctor_adjust') ?? defaultDoctorAdjustReasons,
      callReminders: CallReminder.listFrom(settings['call_reminders']),
      whenClosed: WhenClosed.of(settings['when_closed']),
      notHereAfter: NotHereRule.of(settings['not_here_after']),
      patientWhatsapp: whatsappOf(settings['patient_whatsapp']),
      webReplies: WebReplies.fromMap(settings['web_replies']),
    );
  }

  /// The clinic's WhatsApp number as `set_clinic_rules` checks it: E.164, `+` and 8 to 15 digits.
  static final RegExp whatsappPattern = RegExp(r'^\+[1-9][0-9]{7,14}$');

  static String? whatsappOf(Object? v) =>
      v is String && whatsappPattern.hasMatch(v.trim()) ? v.trim() : null;

  static List<Reason>? _list(Object? reasons, String key) {
    if (reasons is! Map || reasons[key] is! List) {
      return null;
    }
    return <Reason>[for (final Object? r in reasons[key] as List<dynamic>) ?Reason.fromMap(r)];
  }

  static const List<Reason> defaultMoveReasons = <Reason>[
    Reason(code: 'urgent'),
    Reason(code: 'elderly'),
    Reason(code: 'child'),
    Reason(code: 'doctor_request'),
    Reason(code: 'back_from_test'),
  ];
  static const List<Reason> defaultCancelReasons = <Reason>[
    Reason(code: 'patient_called'),
    Reason(code: 'doctor_away'),
    Reason(code: 'booked_by_mistake'),
  ];

  static const List<Reason> defaultDiscountReasons = <Reason>[
    Reason(code: 'family'),
    Reason(code: 'staff'),
    Reason(code: 'follow_up'),
    Reason(code: 'loyal'),
    Reason(code: 'doctor_request'),
  ];
  static const List<Reason> defaultVoidReasons = <Reason>[
    Reason(code: 'wrong_patient'),
    Reason(code: 'wrong_service'),
    Reason(code: 'entered_twice'),
  ];
  static const List<Reason> defaultRefundReasons = <Reason>[
    Reason(code: 'patient_returned'),
    Reason(code: 'overcharged'),
    Reason(code: 'not_done'),
  ];

  /// Why an expense is reversed (specs/014 R11, list `expense_reverse`).
  static const List<Reason> defaultExpenseReverseReasons = <Reason>[
    Reason(code: 'entered_twice'),
    Reason(code: 'wrong_amount'),
    Reason(code: 'wrong_item'),
    Reason(code: 'not_paid'),
    Reason(code: 'money_returned'),
  ];

  /// Why a doctor's balance is adjusted by hand (specs/015 T044, list `doctor_adjust`).
  static const List<Reason> defaultDoctorAdjustReasons = <Reason>[
    Reason(code: 'bonus'),
    Reason(code: 'penalty'),
    Reason(code: 'correction'),
    Reason(code: 'other'),
  ];

  final String country;
  final String timezone;
  final int weekStart;
  final String currency;
  final bool use24h;
  final BookingSettings booking;
  final VisitSettings visit;
  final ApprovalPolicy approval;
  final PatientRules patients;

  /// Calling patients in: the sentence the call bar shows (`settings.calling`).
  final CallSettings calling;

  /// Hour (clinic-local, 0-6) when the working day turns over; `settings.cash.day_change_hour`.
  final int dayChangeHour;
  final List<Reason> moveReasons;
  final List<Reason> cancelReasons;
  final List<Reason> discountReasons;
  final List<Reason> voidReasons;
  final List<Reason> refundReasons;

  /// Why an expense is reversed (`settings.reasons.expense_reverse`, specs/014 R9).
  final List<Reason> expenseReverseReasons;

  /// Why a doctor's balance is adjusted by hand (`settings.reasons.doctor_adjust`, specs/015).
  final List<Reason> doctorAdjustReasons;

  /// The calls reception makes before or after a booking (`settings.call_reminders`); empty = off,
  /// and the Desk keeps its "confirm tomorrow's bookings" item.
  final List<CallReminder> callReminders;

  /// What a doctor whose bookings are closed for today still does (`settings.when_closed`).
  final WhenClosed whenClosed;

  /// "Not here ✗" puts the called patient back after this many patients (`settings.not_here_after`).
  final int notHereAfter;

  /// The clinic's WhatsApp number (`settings.patient_whatsapp`, E.164): with it, each call about a
  /// change offers a prepared WhatsApp message (specs/011 R10). Null: no WhatsApp button.
  final String? patientWhatsapp;

  /// The WhatsApp replies offered after a website request is confirmed or declined (specs/031 C).
  final WebReplies webReplies;

  String get phoneRegion => RegionDefaults.forCountry(country).phoneRegion;
}
