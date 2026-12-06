import 'package:equatable/equatable.dart';
import 'package:synapse/core/support/domain/support_info.dart';

/// One way to pay for a renewal.
class PaymentMethod extends Equatable {
  const PaymentMethod({
    required this.kind,
    required this.labelEn,
    required this.labelAr,
    required this.detail,
  });

  final String kind;
  final String labelEn;
  final String labelAr;
  final String detail;

  @override
  List<Object?> get props => <Object?>[kind, labelEn, labelAr, detail];
}

/// The renewal contact (`platform_settings.licence_contact`).
class LicenceContact extends Equatable {
  const LicenceContact({
    required this.phone,
    required this.whatsapp,
    required this.hoursEn,
    required this.hoursAr,
    required this.methods,
  });

  /// Used until the server row syncs, and whenever it is unreadable. The owner replaces these
  /// numbers in the console (specs/008 supabase-steps); they are never shown as a real contact
  /// without that step.
  static const LicenceContact builtIn = LicenceContact(
    phone: '+201000000000',
    whatsapp: '+201000000000',
    hoursEn: 'Every day, 9 am to 9 pm',
    hoursAr: 'يوميًا من ٩ صباحًا إلى ٩ مساءً',
    methods: <PaymentMethod>[],
  );

  static const int _maxMethods = 8;
  static const int _maxHours = 60;
  static const int _maxText = 120;
  static const Set<String> _kinds = <String>{
    'bank_transfer',
    'instapay',
    'vodafone_cash',
    'fawry',
    'cash_office',
    'other',
  };
  static final RegExp _e164 = RegExp(r'^\+[1-9][0-9]{6,14}$');

  final String phone;
  final String whatsapp;
  final String hoursEn;
  final String hoursAr;
  final List<PaymentMethod> methods;

  /// The digits of [whatsapp] for WhatsApp Web (`https://web.whatsapp.com/send?phone=<digits>`).
  String get whatsappDigits => whatsapp.replaceAll(RegExp('[^0-9]'), '');

  /// Reads the server value. Any bad field gives [builtIn] for that field only; a bad phone
  /// gives [builtIn] as a whole.
  static LicenceContact fromJson(Object? json) {
    if (json is! Map) {
      return builtIn;
    }
    final Object? rawPhone = json['phone'];
    if (rawPhone is! String || !_e164.hasMatch(rawPhone)) {
      return builtIn;
    }
    final Object? rawWa = json['whatsapp'];
    final String wa = rawWa is String && _e164.hasMatch(rawWa) ? rawWa : rawPhone;
    String hours(Object? v, String fallback) =>
        v is String && v.isNotEmpty && v.length <= _maxHours ? v : fallback;
    final List<PaymentMethod> methods = <PaymentMethod>[];
    final Object? rawMethods = json['methods'];
    if (rawMethods is List) {
      for (final Object? m in rawMethods) {
        if (methods.length >= _maxMethods) {
          break;
        }
        if (m is! Map) {
          continue;
        }
        final Object? kind = m['kind'];
        final Object? en = m['label_en'];
        final Object? ar = m['label_ar'];
        final Object? detail = m['detail'];
        if (kind is String &&
            _kinds.contains(kind) &&
            en is String &&
            ar is String &&
            detail is String &&
            en.length <= _maxText &&
            ar.length <= _maxText &&
            detail.length <= _maxText) {
          methods.add(PaymentMethod(kind: kind, labelEn: en, labelAr: ar, detail: detail));
        }
      }
    }
    return LicenceContact(
      phone: rawPhone,
      whatsapp: wa,
      hoursEn: hours(json['hours_en'], builtIn.hoursEn),
      hoursAr: hours(json['hours_ar'], builtIn.hoursAr),
      methods: methods,
    );
  }

  /// The renewal contact with the Synapse team's support details on top (Support & contact in the
  /// console): its first phone, first WhatsApp number and availability replace this contact's when they
  /// are set. Anything not set keeps the old single `licence_contact` value; the ways to pay stay.
  LicenceContact withSupport(SupportInfo support) {
    final String? phone = support.phones.isEmpty ? null : support.phones.first.value;
    final String? wa = support.whatsapp.isEmpty ? null : support.whatsapp.first.value;
    return LicenceContact(
      phone: phone ?? this.phone,
      whatsapp: wa ?? (support.phones.isEmpty ? whatsapp : _whatsappFrom(phone!)),
      hoursEn: support.availability(arabic: false).isEmpty
          ? hoursEn
          : support.availability(arabic: false),
      hoursAr: support.availability(arabic: true).isEmpty
          ? hoursAr
          : support.availability(arabic: true),
      methods: methods,
    );
  }

  /// A support phone stands in for WhatsApp only when it is a mobile number; a hotline keeps the old one.
  String _whatsappFrom(String phone) =>
      SupportRules.numberOk(phone, whatsapp: true) ? phone : whatsapp;

  @override
  List<Object?> get props => <Object?>[phone, whatsapp, hoursEn, hoursAr, methods];
}
