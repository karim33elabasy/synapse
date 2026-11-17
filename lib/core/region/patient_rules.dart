import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/national_id_check.dart';

/// The clinic's patient-file rules: `organizations.settings.patients` (data-model §7), written by
/// `set_clinic_rules`. Absent keys take the country profile's default.
class PatientRules {
  const PatientRules({
    this.adultAge = 18,
    this.nationalIdLabelAr,
    this.nationalIdLabelEn,
    this.nationalIdCheck = NationalIdMode.strict,
    this.hijri = false,
    this.payerKinds = const <String>['insurance', 'company', 'syndicate'],
    this.pregnancyRecheckMonths = 10,
    this.heardFrom = defaultHeardFrom,
  });

  static const List<String> allPayerKinds = <String>[
    'insurance',
    'company',
    'syndicate',
    'government',
  ];
  static const List<String> allHeardFrom = <String>[
    'walk_in',
    'referral',
    'ad',
    'website',
    'other',
  ];
  static const List<String> defaultHeardFrom = allHeardFrom;
  static const Set<String> _keys = <String>{
    'adult_age',
    'national_id_label',
    'national_id_check',
    'hijri',
    'payer_kinds',
    'pregnancy_recheck_months',
    'heard_from',
  };

  /// What a clinic in [country] gets until the owner changes something.
  factory PatientRules.defaultsFor(String country) {
    final CountryProfile p = CountryProfile.of(country);
    final bool checked = p.nationalId.checksum != 'none' || p.nationalId.derives != 'none';
    return PatientRules(
      adultAge: p.adultAgeDefault,
      nationalIdCheck: checked ? NationalIdMode.strict : NationalIdMode.loose,
      hijri: p.hijriDefault,
      payerKinds: p.payerKindsDefault,
    );
  }

  /// Reads `settings.patients`. Anything missing or out of range falls back to the default.
  factory PatientRules.fromMap(Map<String, dynamic>? m, {String country = 'EG'}) {
    final PatientRules d = PatientRules.defaultsFor(country);
    if (m == null) {
      return d;
    }
    final Object? label = m['national_id_label'];
    final Object? age = m['adult_age'];
    final Object? months = m['pregnancy_recheck_months'];
    return PatientRules(
      adultAge: age is int && age >= 15 && age <= 21 ? age : d.adultAge,
      nationalIdLabelAr: label is Map && label['ar'] is String ? label['ar'] as String : null,
      nationalIdLabelEn: label is Map && label['en'] is String ? label['en'] as String : null,
      nationalIdCheck: NationalIdMode.values.firstWhere(
        (NationalIdMode e) => e.name == m['national_id_check'],
        orElse: () => d.nationalIdCheck,
      ),
      hijri: m['hijri'] is bool ? m['hijri'] as bool : d.hijri,
      payerKinds: _subset(m['payer_kinds'], allPayerKinds, nonEmpty: true) ?? d.payerKinds,
      pregnancyRecheckMonths: months is int && months >= 6 && months <= 12 ? months : 10,
      heardFrom: _subset(m['heard_from'], allHeardFrom) ?? d.heardFrom,
    );
  }

  static List<String>? _subset(Object? v, List<String> allowed, {bool nonEmpty = false}) {
    if (v is! List) {
      return null;
    }
    final List<String> out = <String>[
      for (final Object? e in v)
        if (e is String && allowed.contains(e)) e,
    ];
    return (nonEmpty && out.isEmpty) ? null : out;
  }

  /// Null when [m] is acceptable, otherwise the key that is wrong (the server refuses with
  /// `22023 invalid_patient_rules`). Unknown keys are refused.
  static String? validate(Map<String, dynamic> m) {
    for (final String k in m.keys) {
      if (!_keys.contains(k)) {
        return k;
      }
    }
    if (m.containsKey('adult_age')) {
      final Object? v = m['adult_age'];
      if (v is! int || v < 15 || v > 21) {
        return 'adult_age';
      }
    }
    if (m.containsKey('pregnancy_recheck_months')) {
      final Object? v = m['pregnancy_recheck_months'];
      if (v is! int || v < 6 || v > 12) {
        return 'pregnancy_recheck_months';
      }
    }
    if (m.containsKey('national_id_check') &&
        !NationalIdMode.values.any((NationalIdMode e) => e.name == m['national_id_check'])) {
      return 'national_id_check';
    }
    if (m.containsKey('hijri') && m['hijri'] is! bool) {
      return 'hijri';
    }
    if (m.containsKey('national_id_label')) {
      final Object? l = m['national_id_label'];
      if (l is! Map) {
        return 'national_id_label';
      }
      for (final MapEntry<dynamic, dynamic> e in l.entries) {
        if ((e.key != 'ar' && e.key != 'en') ||
            e.value is! String ||
            (e.value as String).length > 40) {
          return 'national_id_label';
        }
      }
    }
    if (m.containsKey('payer_kinds')) {
      final Object? v = m['payer_kinds'];
      if (v is! List || v.isEmpty || v.any((Object? e) => !allPayerKinds.contains(e))) {
        return 'payer_kinds';
      }
    }
    if (m.containsKey('heard_from')) {
      final Object? v = m['heard_from'];
      if (v is! List || v.any((Object? e) => !allHeardFrom.contains(e))) {
        return 'heard_from';
      }
    }
    return null;
  }

  final int adultAge;
  final String? nationalIdLabelAr;
  final String? nationalIdLabelEn;
  final NationalIdMode nationalIdCheck;
  final bool hijri;
  final List<String> payerKinds;
  final int pregnancyRecheckMonths;
  final List<String> heardFrom;

  /// The label to show: the owner's own, else the profile's.
  String labelFor(String lang, CountryProfile profile) {
    final bool ar = lang.startsWith('ar');
    return (ar ? nationalIdLabelAr : nationalIdLabelEn) ??
        (ar ? profile.nationalId.labelAr : profile.nationalId.labelEn);
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
    'adult_age': adultAge,
    if (nationalIdLabelAr != null || nationalIdLabelEn != null)
      'national_id_label': <String, String>{'ar': ?nationalIdLabelAr, 'en': ?nationalIdLabelEn},
    'national_id_check': nationalIdCheck.name,
    'hijri': hijri,
    'payer_kinds': payerKinds,
    'pregnancy_recheck_months': pregnancyRecheckMonths,
    'heard_from': heardFrom,
  };

  PatientRules copyWith({
    int? adultAge,
    String? nationalIdLabelAr,
    String? nationalIdLabelEn,
    NationalIdMode? nationalIdCheck,
    bool? hijri,
    List<String>? payerKinds,
    int? pregnancyRecheckMonths,
    List<String>? heardFrom,
  }) => PatientRules(
    adultAge: adultAge ?? this.adultAge,
    nationalIdLabelAr: nationalIdLabelAr ?? this.nationalIdLabelAr,
    nationalIdLabelEn: nationalIdLabelEn ?? this.nationalIdLabelEn,
    nationalIdCheck: nationalIdCheck ?? this.nationalIdCheck,
    hijri: hijri ?? this.hijri,
    payerKinds: payerKinds ?? this.payerKinds,
    pregnancyRecheckMonths: pregnancyRecheckMonths ?? this.pregnancyRecheckMonths,
    heardFrom: heardFrom ?? this.heardFrom,
  );

  @override
  bool operator ==(Object other) =>
      other is PatientRules &&
      other.adultAge == adultAge &&
      other.nationalIdLabelAr == nationalIdLabelAr &&
      other.nationalIdLabelEn == nationalIdLabelEn &&
      other.nationalIdCheck == nationalIdCheck &&
      other.hijri == hijri &&
      other.pregnancyRecheckMonths == pregnancyRecheckMonths &&
      _same(other.payerKinds, payerKinds) &&
      _same(other.heardFrom, heardFrom);

  static bool _same(List<String> a, List<String> b) =>
      a.length == b.length && Iterable<int>.generate(a.length).every((int i) => a[i] == b[i]);

  @override
  int get hashCode => Object.hash(
    adultAge,
    nationalIdLabelAr,
    nationalIdLabelEn,
    nationalIdCheck,
    hijri,
    pregnancyRecheckMonths,
    Object.hashAll(payerKinds),
    Object.hashAll(heardFrom),
  );
}
