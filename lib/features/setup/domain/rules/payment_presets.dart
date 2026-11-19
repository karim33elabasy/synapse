/// The ways patients commonly pay in each market, suggested on the setup guide's money page (specs/012
/// T080). Pure data: a suggestion the owner ticks or not, never a rule. Codes stay inside the server
/// check `^(cash|card|instapay|wallet|c_[a-z0-9]{4,12})$`; `cash`, `card`, `instapay` and `wallet` are
/// the starting methods every clinic already has, the `c_` ones are added when ticked.
library;

/// One suggested payment method.
class PaymentPreset {
  const PaymentPreset({
    required this.code,
    required this.kind,
    required this.nameAr,
    required this.nameEn,
    required this.destKind,
    this.needsReference = false,
  });

  /// The method's code (`cash`, `card`, `c_banktr` …).
  final String code;

  /// `cash`, `card`, `transfer`, `wallet` or `other` (the server's `payment_methods.kind`).
  final String kind;

  /// The market's own name for it, written on the method when the guide adds it.
  final String nameAr;
  final String nameEn;

  /// The account kind its money usually goes to (`bank`, `wallet`, `owner`, `safe`); null for cash,
  /// which goes to the drawer of the PC that takes it.
  final String? destKind;

  /// Whether reception types a reference (the card slip or transfer number) when collecting.
  final bool needsReference;

  bool get isCash => kind == 'cash';

  String nameFor(String languageCode) => languageCode == 'ar' ? nameAr : nameEn;
}

abstract class PaymentPresets {
  static const PaymentPreset _cash = PaymentPreset(
    code: 'cash',
    kind: 'cash',
    nameAr: 'كاش',
    nameEn: 'Cash',
    destKind: null,
  );
  static const PaymentPreset _card = PaymentPreset(
    code: 'card',
    kind: 'card',
    nameAr: 'كارت',
    nameEn: 'Card',
    destKind: 'bank',
    needsReference: true,
  );
  static const PaymentPreset _bankTransfer = PaymentPreset(
    code: 'c_banktr',
    kind: 'transfer',
    nameAr: 'تحويل بنكي',
    nameEn: 'Bank transfer',
    destKind: 'bank',
    needsReference: true,
  );
  static const PaymentPreset _applePay = PaymentPreset(
    code: 'c_applepay',
    kind: 'card',
    nameAr: 'Apple Pay',
    nameEn: 'Apple Pay',
    destKind: 'bank',
  );

  static const Map<String, List<PaymentPreset>> _byCountry = <String, List<PaymentPreset>>{
    'EG': <PaymentPreset>[
      _cash,
      _card,
      PaymentPreset(
        code: 'instapay',
        kind: 'transfer',
        nameAr: 'إنستاباي',
        nameEn: 'InstaPay',
        destKind: 'bank',
        needsReference: true,
      ),
      PaymentPreset(
        code: 'wallet',
        kind: 'wallet',
        nameAr: 'فودافون كاش',
        nameEn: 'Vodafone Cash',
        destKind: 'wallet',
      ),
      _bankTransfer,
    ],
    'SA': <PaymentPreset>[
      _cash,
      PaymentPreset(
        code: 'card',
        kind: 'card',
        nameAr: 'مدى / بطاقة',
        nameEn: 'mada / card',
        destKind: 'bank',
        needsReference: true,
      ),
      _applePay,
      PaymentPreset(
        code: 'c_stcpay',
        kind: 'wallet',
        nameAr: 'STC Pay',
        nameEn: 'STC Pay',
        destKind: 'wallet',
      ),
      _bankTransfer,
    ],
    'AE': <PaymentPreset>[_cash, _card, _applePay, _bankTransfer],
    'KW': <PaymentPreset>[
      _cash,
      PaymentPreset(
        code: 'c_knet',
        kind: 'card',
        nameAr: 'كي نت',
        nameEn: 'KNET',
        destKind: 'bank',
        needsReference: true,
      ),
      _card,
      _bankTransfer,
    ],
    'QA': <PaymentPreset>[_cash, _card, _bankTransfer],
    'BH': <PaymentPreset>[
      _cash,
      _card,
      PaymentPreset(
        code: 'c_benefit',
        kind: 'wallet',
        nameAr: 'بنفت باي',
        nameEn: 'BenefitPay',
        destKind: 'bank',
      ),
      _bankTransfer,
    ],
    'OM': <PaymentPreset>[_cash, _card, _bankTransfer],
  };

  /// The methods suggested for [country] (ISO code), cash first. Any other country gets cash, card and
  /// bank transfer.
  static List<PaymentPreset> forCountry(String country) =>
      _byCountry[country.trim().toUpperCase()] ??
      const <PaymentPreset>[_cash, _card, _bankTransfer];

  /// The suggestion with [code] for [country], or null.
  static PaymentPreset? find(String country, String code) {
    for (final PaymentPreset p in forCountry(country)) {
      if (p.code == code) {
        return p;
      }
    }
    return null;
  }

  /// The account kind a method of [methodKind] usually pays into: cards and transfers to the bank,
  /// wallets to a wallet account; null for cash (the drawer).
  static String? recommendedAccountKind(String methodKind) => switch (methodKind) {
    'cash' => null,
    'wallet' => 'wallet',
    'other' => 'owner',
    _ => 'bank',
  };
}
