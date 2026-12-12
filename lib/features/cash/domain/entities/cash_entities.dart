import 'package:equatable/equatable.dart';

/// Where money can sit (specs/006 data-model §2).
enum CashAccountKind {
  drawer('drawer'),
  safe('safe'),
  bank('bank'),
  owner('owner'),
  wallet('wallet');

  const CashAccountKind(this.value);
  final String value;

  static CashAccountKind fromValue(Object? v) =>
      CashAccountKind.values.firstWhere((CashAccountKind k) => k.value == v, orElse: () => owner);
}

class CashAccount extends Equatable {
  const CashAccount({
    required this.id,
    required this.kind,
    required this.nameAr,
    required this.nameEn,
    required this.deviceId,
    required this.isActive,
  });

  final String id;
  final CashAccountKind kind;

  /// Empty for the starting "Owner" account and for drawers: the screen shows the glossary text.
  final String nameAr;
  final String nameEn;
  final String? deviceId;
  final bool isActive;

  /// The names the clinic got from the starting seed (QA2 F12): until the owner renames them they stand for "some bank
  /// or wallet", not the clinic's real account.
  static const Set<String> seededNames = <String>{
    'Bank account',
    'InstaPay / wallet',
    'Card machine (bank)',
  };

  bool get isGenericSeed => kind != CashAccountKind.drawer && seededNames.contains(nameEn.trim());

  String? nameFor(String languageCode) {
    final String v = languageCode == 'ar' ? nameAr : nameEn;
    return v.isEmpty ? null : v;
  }

  @override
  List<Object?> get props => <Object?>[id, kind, nameAr, nameEn, deviceId, isActive];
}

/// Today's non-cash money that went to one account (specs/012 R9), from the server's `account_money`.
class AccountMoney extends Equatable {
  const AccountMoney({required this.account, required this.totalMinor});

  final CashAccount account;
  final int totalMinor;

  @override
  List<Object?> get props => <Object?>[account, totalMinor];
}

/// One non-cash or cash method's total on a day, kept on the closing (`method_totals`).
class MethodTotal extends Equatable {
  const MethodTotal({
    required this.methodId,
    required this.kind,
    required this.count,
    required this.totalMinor,
    this.matches,
  });

  factory MethodTotal.fromJson(Map<String, dynamic> j) => MethodTotal(
    methodId: (j['method_id'] as String?) ?? '',
    kind: (j['kind'] as String?) ?? 'other',
    count: (j['count'] as num?)?.toInt() ?? 0,
    totalMinor: (j['total_minor'] as num?)?.toInt() ?? 0,
    matches: j['matches'] as bool?,
  );

  final String methodId;
  final String kind;
  final int count;
  final int totalMinor;

  /// "Matches the machine or bank" tick at closing; null when the method was not checked.
  final bool? matches;

  MethodTotal withMatches(bool? value) => MethodTotal(
    methodId: methodId,
    kind: kind,
    count: count,
    totalMinor: totalMinor,
    matches: value,
  );

  Map<String, Object?> toJson() => <String, Object?>{
    'method_id': methodId,
    'kind': kind,
    'count': count,
    'total_minor': totalMinor,
    'matches': matches,
  };

  @override
  List<Object?> get props => <Object?>[methodId, kind, count, totalMinor, matches];
}

class CashClosing extends Equatable {
  const CashClosing({
    required this.id,
    required this.cashDayId,
    required this.countedMinor,
    required this.expectedMinor,
    required this.differenceMinor,
    required this.differenceReason,
    required this.methodTotals,
    required this.closedBy,
    required this.closedAt,
    required this.closedElsewhere,
  });

  final String id;
  final String cashDayId;
  final int countedMinor;
  final int expectedMinor;
  final int differenceMinor;
  final String? differenceReason;
  final List<MethodTotal> methodTotals;
  final String closedBy;
  final DateTime closedAt;
  final bool closedElsewhere;

  @override
  List<Object?> get props => <Object?>[
    id,
    cashDayId,
    countedMinor,
    expectedMinor,
    differenceMinor,
    differenceReason,
    methodTotals,
    closedBy,
    closedAt,
    closedElsewhere,
  ];
}

class CashDay extends Equatable {
  const CashDay({
    required this.id,
    required this.branchId,
    required this.cashAccountId,
    required this.deviceId,
    required this.businessDate,
    required this.openingMinor,
    required this.previousClosingMinor,
    required this.openingDifferenceReason,
    required this.openedBy,
    required this.openedAt,
    required this.autoOpened,
    this.closing,
  });

  final String id;
  final String branchId;
  final String cashAccountId;
  final String deviceId;

  /// `yyyy-MM-dd`, the working date chosen at opening.
  final String businessDate;
  final int openingMinor;
  final int? previousClosingMinor;
  final String? openingDifferenceReason;
  final String openedBy;
  final DateTime openedAt;
  final bool autoOpened;
  final CashClosing? closing;

  bool get isOpen => closing == null;

  @override
  List<Object?> get props => <Object?>[
    id,
    branchId,
    cashAccountId,
    deviceId,
    businessDate,
    openingMinor,
    previousClosingMinor,
    openingDifferenceReason,
    openedBy,
    openedAt,
    autoOpened,
    closing,
  ];
}

class CashTransfer extends Equatable {
  const CashTransfer({
    required this.id,
    required this.cashDayId,
    required this.fromAccountId,
    required this.toAccountId,
    required this.amountMinor,
    required this.note,
    required this.reversesTransferId,
    required this.reason,
    required this.movedBy,
    required this.movedAt,
  });

  final String id;
  final String cashDayId;
  final String fromAccountId;
  final String toAccountId;

  /// Positive for a transfer, negative for the reversal of one.
  final int amountMinor;
  final String? note;
  final String? reversesTransferId;
  final String? reason;
  final String movedBy;
  final DateTime movedAt;

  bool get isReversal => reversesTransferId != null;

  @override
  List<Object?> get props => <Object?>[
    id,
    cashDayId,
    fromAccountId,
    toAccountId,
    amountMinor,
    note,
    reversesTransferId,
    reason,
    movedBy,
    movedAt,
  ];
}

/// A cash day with the numbers computed from its rows (never stored): expected cash is
/// opening + cash in + cash out (refunds, negative) - transfers.
class CashDayView extends Equatable {
  const CashDayView({
    required this.day,
    required this.deviceName,
    required this.cashInMinor,
    required this.cashOutMinor,
    required this.transfersMinor,
    this.expensesMinor = 0,
    this.expenses = const <DayExpense>[],
    this.doctorPayoutsMinor = 0,
    this.addedMinor = 0,
    required this.methods,
    required this.transfers,
    required this.lateCount,
    this.openedByName = '',
  });

  final CashDay day;
  final String deviceName;

  /// Who opened this vault (many receptionists may each open one on the same day).
  final String openedByName;
  final int cashInMinor;
  final int cashOutMinor;
  final int transfersMinor;

  /// The day's drawer expenses, net of reversals (specs/014).
  final int expensesMinor;

  /// Each expense of the day, for the closing sheet and the printed report.
  final List<DayExpense> expenses;

  /// Paid to doctors from the drawer (payouts and advances), net of withholding and reversals
  /// (specs/015).
  final int doctorPayoutsMinor;

  /// Money put into the drawer during the day (review C item 20).
  final int addedMinor;

  /// Every method used on the day, cash included.
  final List<MethodTotal> methods;
  final List<CashTransfer> transfers;

  /// Payments and transfers that reached the clinic after the day was closed.
  final int lateCount;

  int get expectedMinor =>
      day.openingMinor +
      cashInMinor +
      cashOutMinor -
      transfersMinor -
      expensesMinor -
      doctorPayoutsMinor +
      addedMinor;

  @override
  List<Object?> get props => <Object?>[
    day,
    deviceName,
    openedByName,
    cashInMinor,
    cashOutMinor,
    transfersMinor,
    expensesMinor,
    expenses,
    doctorPayoutsMinor,
    addedMinor,
    methods,
    transfers,
    lateCount,
  ];
}

/// `settings.cash` (specs/006 data-model §1). All of it is the owner's choice in Settings.
class CashSettings extends Equatable {
  const CashSettings({
    this.differenceThresholdMinor = 5000,
    this.requireOpenDay = true,
    this.dayChangeHour = 4,
    this.floatMinor,
    this.countHelper = true,
    this.hiddenDenominations = const <int>[],
    this.printClosing = true,
    this.checkMethods = const <String>['card', 'transfer'],
    this.todayHome = 'receptionists',
  });

  factory CashSettings.fromJson(Map<String, dynamic>? m) {
    if (m == null) {
      return const CashSettings();
    }
    int? asInt(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);
    const CashSettings d = CashSettings();
    return CashSettings(
      differenceThresholdMinor:
          asInt(m['difference_threshold_minor']) ?? d.differenceThresholdMinor,
      requireOpenDay: m['require_open_day'] is bool
          ? m['require_open_day'] as bool
          : d.requireOpenDay,
      dayChangeHour: (asInt(m['day_change_hour']) ?? d.dayChangeHour).clamp(0, 6),
      floatMinor: asInt(m['float_minor']),
      countHelper: m['count_helper'] is bool ? m['count_helper'] as bool : d.countHelper,
      hiddenDenominations: <int>[
        if (m['hidden_denominations'] is List)
          for (final Object? v in m['hidden_denominations'] as List<dynamic>)
            if (asInt(v) != null) asInt(v)!,
      ],
      printClosing: m['print_closing'] is bool ? m['print_closing'] as bool : d.printClosing,
      checkMethods: m['check_methods'] is List
          ? <String>[for (final Object? v in m['check_methods'] as List<dynamic>) '$v']
          : d.checkMethods,
      todayHome: m['today_home'] == 'everyone' ? 'everyone' : 'receptionists',
    );
  }

  final int differenceThresholdMinor;
  final bool requireOpenDay;
  final int dayChangeHour;
  final int? floatMinor;
  final bool countHelper;
  final List<int> hiddenDenominations;
  final bool printClosing;
  final List<String> checkMethods;
  final String todayHome;

  Map<String, Object?> toJson() => <String, Object?>{
    'difference_threshold_minor': differenceThresholdMinor,
    'require_open_day': requireOpenDay,
    'day_change_hour': dayChangeHour,
    'float_minor': floatMinor,
    'count_helper': countHelper,
    'hidden_denominations': hiddenDenominations,
    'print_closing': printClosing,
    'check_methods': checkMethods,
    'today_home': todayHome,
  };

  CashSettings copyWith({
    int? differenceThresholdMinor,
    bool? requireOpenDay,
    int? dayChangeHour,
    int? floatMinor,
    bool clearFloat = false,
    bool? countHelper,
    List<int>? hiddenDenominations,
    bool? printClosing,
    List<String>? checkMethods,
    String? todayHome,
  }) => CashSettings(
    differenceThresholdMinor: differenceThresholdMinor ?? this.differenceThresholdMinor,
    requireOpenDay: requireOpenDay ?? this.requireOpenDay,
    dayChangeHour: dayChangeHour ?? this.dayChangeHour,
    floatMinor: clearFloat ? null : (floatMinor ?? this.floatMinor),
    countHelper: countHelper ?? this.countHelper,
    hiddenDenominations: hiddenDenominations ?? this.hiddenDenominations,
    printClosing: printClosing ?? this.printClosing,
    checkMethods: checkMethods ?? this.checkMethods,
    todayHome: todayHome ?? this.todayHome,
  );

  @override
  List<Object?> get props => <Object?>[
    differenceThresholdMinor,
    requireOpenDay,
    dayChangeHour,
    floatMinor,
    countHelper,
    hiddenDenominations,
    printClosing,
    checkMethods,
    todayHome,
  ];
}

/// Everything the closing report prints (specs/006 US3): the day, the clinic's names and the people.
class ClosingReport extends Equatable {
  const ClosingReport({
    required this.view,
    required this.clinicName,
    required this.branchName,
    required this.currency,
    required this.paperA4,
    required this.openedByName,
    required this.closedByName,
    required this.accounts,
    required this.methodNames,
    this.logo,
  });

  final CashDayView view;
  final String clinicName;
  final String branchName;
  final String currency;
  final bool paperA4;
  final String openedByName;
  final String closedByName;

  /// Every account of the clinic by id (to name a transfer's destination).
  final Map<String, CashAccount> accounts;

  /// Method id to its code and the owner's own names (empty when never renamed).
  final Map<String, ({String code, String nameAr, String nameEn})> methodNames;
  final List<int>? logo;

  /// The same report with the logo this PC has cached (the repository adds it).
  ClosingReport withLogo(List<int>? bytes) => ClosingReport(
    view: view,
    clinicName: clinicName,
    branchName: branchName,
    currency: currency,
    paperA4: paperA4,
    openedByName: openedByName,
    closedByName: closedByName,
    accounts: accounts,
    methodNames: methodNames,
    logo: bytes,
  );

  @override
  List<Object?> get props => <Object?>[
    view,
    clinicName,
    branchName,
    currency,
    paperA4,
    openedByName,
    closedByName,
    accounts,
    methodNames,
    logo,
  ];
}

/// One drawer expense on the closing (specs/014): what for, how much, to whom, who recorded it.
class DayExpense extends Equatable {
  const DayExpense({
    required this.id,
    required this.amountMinor,
    required this.categoryAr,
    required this.categoryEn,
    required this.recordedBy,
    required this.at,
    this.paidTo,
    this.isReversal = false,
  });

  final String id;
  final int amountMinor;
  final String categoryAr;
  final String categoryEn;
  final String recordedBy;
  final DateTime at;
  final String? paidTo;
  final bool isReversal;

  String category(String languageCode) => languageCode == 'en' && categoryEn.isNotEmpty
      ? categoryEn
      : (categoryAr.isNotEmpty ? categoryAr : categoryEn);

  @override
  List<Object?> get props => <Object?>[
    id,
    amountMinor,
    categoryAr,
    categoryEn,
    recordedBy,
    at,
    paidTo,
    isReversal,
  ];
}

/// Money put into a drawer, waiting for the owner's answer (review C item 20).
class CashInRow extends Equatable {
  const CashInRow({
    required this.id,
    required this.amountMinor,
    required this.source,
    required this.reason,
    required this.movedAt,
    required this.who,
  });

  final String id;
  final int amountMinor;

  /// `owner`, `safe`, `bank`, `change` or `other`.
  final String source;
  final String reason;
  final String movedAt;
  final String who;

  @override
  List<Object?> get props => <Object?>[id, amountMinor, source, reason, movedAt, who];
}
