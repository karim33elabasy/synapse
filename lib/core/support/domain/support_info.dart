import 'package:equatable/equatable.dart';

/// A social network (or the website) the Synapse team can list.
enum SupportNetwork { facebook, instagram, tiktok, youtube, linkedin, x, website }

/// One labelled way to reach the team: a phone or WhatsApp number, or an email address.
class SupportContact extends Equatable {
  const SupportContact({required this.label, required this.value});

  /// "Sales", "Support"…; may be empty.
  final String label;

  /// The number (E.164, or a 5-digit hotline for phones) or the email address.
  final String value;

  @override
  List<Object?> get props => <Object?>[label, value];
}

/// The Synapse team's support and contact details (`platform_settings.support_contact`), managed in
/// the admin console and synced to every clinic (migration 20270511010000_support_settings).
///
/// The server checks every field; [fromJson] checks them again with the same rules ([SupportRules])
/// and drops what does not pass, so a bad value never reaches a link.
class SupportInfo extends Equatable {
  const SupportInfo({
    this.phones = const <SupportContact>[],
    this.whatsapp = const <SupportContact>[],
    this.emails = const <SupportContact>[],
    this.availabilityEn = '',
    this.availabilityAr = '',
    this.messageEn = '',
    this.messageAr = '',
    this.social = const <SupportNetwork, String>{},
  });

  static const SupportInfo empty = SupportInfo();
  static const int maxItems = 5;

  /// What the page shows while the platform has saved nothing (or it has not synced yet): the team's
  /// support e-mail, so the page is never empty.
  static const SupportInfo fallback = SupportInfo(
    emails: <SupportContact>[SupportContact(label: 'Support', value: 'support@bondxtech.com')],
  );

  final List<SupportContact> phones;
  final List<SupportContact> whatsapp;
  final List<SupportContact> emails;
  final String availabilityEn;
  final String availabilityAr;
  final String messageEn;
  final String messageAr;

  /// The networks that have a link, in [SupportNetwork] order.
  final Map<SupportNetwork, String> social;

  /// Nothing set: the screen shows its empty state.
  bool get isEmpty =>
      phones.isEmpty &&
      whatsapp.isEmpty &&
      emails.isEmpty &&
      availabilityEn.isEmpty &&
      availabilityAr.isEmpty &&
      messageEn.isEmpty &&
      messageAr.isEmpty &&
      social.isEmpty;

  /// The availability text in [arabic] or English, falling back to the other language.
  String availability({required bool arabic}) =>
      _pick(arabic ? availabilityAr : availabilityEn, arabic ? availabilityEn : availabilityAr);

  /// The support message in [arabic] or English, falling back to the other language.
  String message({required bool arabic}) =>
      _pick(arabic ? messageAr : messageEn, arabic ? messageEn : messageAr);

  static String _pick(String first, String other) => first.isNotEmpty ? first : other;

  /// Reads the synced value; anything unreadable is left out (a wholly bad value gives [empty]).
  static SupportInfo fromJson(Object? json) {
    if (json is! Map) {
      return empty;
    }
    List<SupportContact> list(String key, String field, bool Function(String) ok) {
      final Object? raw = json[key];
      final List<SupportContact> out = <SupportContact>[];
      if (raw is! List) {
        return out;
      }
      for (final Object? item in raw) {
        if (out.length >= maxItems) {
          break;
        }
        if (item is! Map) {
          continue;
        }
        final Object? value = item[field];
        final Object? label = item['label'];
        if (value is String && ok(value.trim())) {
          out.add(
            SupportContact(
              label: label is String && label.length <= 60 ? label.trim() : '',
              value: value.trim(),
            ),
          );
        }
      }
      return out;
    }

    String text(String key, int max) {
      final Object? v = json[key];
      return v is String && v.length <= max ? v.trim() : '';
    }

    final Map<SupportNetwork, String> social = <SupportNetwork, String>{};
    final Object? rawSocial = json['social'];
    if (rawSocial is Map) {
      for (final SupportNetwork n in SupportNetwork.values) {
        final Object? url = rawSocial[n.name];
        if (url is String && SupportRules.linkOk(n, url.trim())) {
          social[n] = url.trim();
        }
      }
    }
    return SupportInfo(
      phones: list('phones', 'number', (String v) => SupportRules.numberOk(v, whatsapp: false)),
      whatsapp: list('whatsapp', 'number', (String v) => SupportRules.numberOk(v, whatsapp: true)),
      emails: list('emails', 'address', SupportRules.emailOk),
      availabilityEn: text('availability_en', 300),
      availabilityAr: text('availability_ar', 300),
      messageEn: text('message_en', 500),
      messageAr: text('message_ar', 500),
      social: social,
    );
  }

  @override
  List<Object?> get props => <Object?>[
    phones,
    whatsapp,
    emails,
    availabilityEn,
    availabilityAr,
    messageEn,
    messageAr,
    social,
  ];
}

/// The checks of `platform_support_set` (and the console), mirrored for the app.
abstract final class SupportRules {
  static final RegExp _e164 = RegExp(r'^\+[1-9][0-9]{7,14}$');
  static final RegExp _hotline = RegExp(r'^1[0-9]{4}$');
  static final RegExp _egMobile = RegExp(r'^\+201[0125][0-9]{8}$');
  static final RegExp _eg = RegExp(r'^\+20(1[0125][0-9]{8}|[2-9][0-9]{7,8})$');
  static final RegExp _sa = RegExp(r'^\+966([1-9][0-9]{7,8}|800[0-9]{7})$');
  static final RegExp _ae = RegExp(r'^\+971[1-9][0-9]{7,8}$');
  static final RegExp _gulf8Prefix = RegExp(r'^\+(965|974|973|968)');
  static final RegExp _gulf8 = RegExp(r'^\+(965|974|973|968)[1-9][0-9]{7}$');
  static final RegExp _email = RegExp(
    r'^[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}$',
  );
  static final RegExp _https = RegExp(
    r'^https://([A-Za-z0-9.-]+\.[A-Za-z]{2,})(:[0-9]{1,5})?([/?#]\S*)?$',
  );

  /// A support phone (also a 5-digit Egyptian hotline) or, with [whatsapp], a WhatsApp number.
  static bool numberOk(String n, {required bool whatsapp}) {
    if (!whatsapp && _hotline.hasMatch(n)) {
      return true;
    }
    if (!_e164.hasMatch(n)) {
      return false;
    }
    if (n.startsWith('+20')) {
      return (whatsapp ? _egMobile : _eg).hasMatch(n);
    }
    if (n.startsWith('+966')) {
      return _sa.hasMatch(n);
    }
    if (n.startsWith('+971')) {
      return _ae.hasMatch(n);
    }
    if (_gulf8Prefix.hasMatch(n)) {
      return _gulf8.hasMatch(n);
    }
    return true;
  }

  static bool emailOk(String e) => e.length <= 254 && _email.hasMatch(e);

  /// An https link on [network]'s own host (the website: any host).
  static bool linkOk(SupportNetwork network, String url) {
    final RegExpMatch? m = url.length <= 300 ? _https.firstMatch(url) : null;
    if (m == null) {
      return false;
    }
    final String host = m.group(1)!.toLowerCase();
    bool on(List<String> domains) => domains.any((String d) => host == d || host.endsWith('.$d'));
    return switch (network) {
      SupportNetwork.facebook => on(<String>['facebook.com', 'fb.com']),
      SupportNetwork.instagram => on(<String>['instagram.com']),
      SupportNetwork.tiktok => on(<String>['tiktok.com']),
      SupportNetwork.youtube => on(<String>['youtube.com', 'youtu.be']),
      SupportNetwork.linkedin => on(<String>['linkedin.com']),
      SupportNetwork.x => on(<String>['x.com', 'twitter.com']),
      SupportNetwork.website => true,
    };
  }
}
