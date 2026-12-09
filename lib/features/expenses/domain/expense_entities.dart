import 'package:equatable/equatable.dart';

/// Who an expense item is charged to: the whole clinic (overhead: salaries, marketing), one branch (rent,
/// electricity), or possibly one doctor (lab work, a doctor's own materials). Only a [doctor] item
/// lets an expense name a doctor or a patient's service.
enum ExpenseScope {
  clinic('clinic'),
  branch('branch'),
  doctor('doctor');

  const ExpenseScope(this.wire);

  final String wire;

  static ExpenseScope parse(Object? v) =>
      values.where((ExpenseScope s) => s.wire == v).firstOrNull ?? clinic;

  /// The scope a preset item starts with (the server gives the same one).
  static ExpenseScope ofPreset(String? key) => switch (key) {
    'lab' || 'medical_materials' => doctor,
    'rent' || 'utilities' || 'internet' || 'maintenance' || 'cleaning' => branch,
    _ => clinic,
  };
}

/// One of the clinic's expense items (specs/014 R4).
class ExpenseCategory extends Equatable {
  const ExpenseCategory({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    this.presetKey,
    this.sort = 0,
    this.desk = false,
    this.isActive = true,
    this.scope = ExpenseScope.clinic,
  });

  final String id;
  final String nameAr;
  final String nameEn;
  final String? presetKey;
  final int sort;

  /// Offered in the receptionist's quick sheet.
  final bool desk;
  final bool isActive;

  /// Who the item is charged to.
  final ExpenseScope scope;

  /// An expense of this item may name a doctor (and a patient's service).
  bool get forDoctor => scope == ExpenseScope.doctor;

  /// The name in the app's language, falling back to the other one.
  String name(String languageCode) {
    final String preferred = languageCode == 'en' ? nameEn : nameAr;
    return preferred.isNotEmpty ? preferred : (languageCode == 'en' ? nameAr : nameEn);
  }

  ExpenseCategory copyWith({
    String? nameAr,
    String? nameEn,
    int? sort,
    bool? desk,
    bool? isActive,
    ExpenseScope? scope,
  }) => ExpenseCategory(
    id: id,
    nameAr: nameAr ?? this.nameAr,
    nameEn: nameEn ?? this.nameEn,
    presetKey: presetKey,
    sort: sort ?? this.sort,
    desk: desk ?? this.desk,
    isActive: isActive ?? this.isActive,
    scope: scope ?? this.scope,
  );

  @override
  List<Object?> get props => <Object?>[id, nameAr, nameEn, presetKey, sort, desk, isActive, scope];
}

/// Where a bill photo stands.
enum PhotoState { none, waiting, uploaded }

/// Money paid out (specs/014). Insert-only: a mistake is a second row with the negative amount.
class Expense extends Equatable {
  const Expense({
    required this.id,
    required this.branchId,
    required this.categoryId,
    required this.amountMinor,
    required this.accountId,
    required this.spentAt,
    required this.recordedBy,
    required this.createdAt,
    this.cashDayId,
    this.paidTo,
    this.note,
    this.reference,
    this.doctorId,
    this.vatMinor,
    this.supplierTaxNo,
    this.templateId,
    this.approvalId,
    this.reversesExpenseId,
    this.reason,
    this.photoPath,
    this.photoState = PhotoState.none,
    this.reversedBy,
    this.recordedByName = '',
    this.deviceId,
    this.toReview = false,
    this.vendorId,
    this.paysVendor = false,
  });

  final String id;
  final String branchId;
  final String categoryId;

  /// Minor units; negative only for a reversal.
  final int amountMinor;
  final String accountId;

  /// The clinic day it counts on (`yyyy-MM-dd`).
  final String spentAt;
  final String recordedBy;
  final DateTime createdAt;
  final String? cashDayId;
  final String? paidTo;
  final String? note;
  final String? reference;
  final String? doctorId;
  final int? vatMinor;
  final String? supplierTaxNo;
  final String? templateId;
  final String? approvalId;
  final String? reversesExpenseId;
  final String? reason;
  final String? photoPath;
  final PhotoState photoState;

  /// The id of the row that reverses this one, when there is one.
  final String? reversedBy;
  final String recordedByName;
  final String? deviceId;

  /// An open "To review" flag on this row (synced from the server's `review_flags`).
  final bool toReview;

  /// The outside party (lab, supplier) this expense is for.
  final String? vendorId;

  /// It pays down what the clinic owes [vendorId] (false: bought and paid on the spot).
  final bool paysVendor;

  bool get isReversal => reversesExpenseId != null;

  bool get isReversed => reversedBy != null;

  @override
  List<Object?> get props => <Object?>[
    id,
    branchId,
    categoryId,
    amountMinor,
    accountId,
    spentAt,
    recordedBy,
    createdAt,
    cashDayId,
    paidTo,
    note,
    reference,
    doctorId,
    vatMinor,
    supplierTaxNo,
    templateId,
    approvalId,
    reversesExpenseId,
    reason,
    photoPath,
    photoState,
    reversedBy,
    recordedByName,
    deviceId,
    toReview,
    vendorId,
    paysVendor,
  ];
}

/// A monthly expense recorded with one tap (never by itself).
class ExpenseTemplate extends Equatable {
  const ExpenseTemplate({
    required this.id,
    required this.branchId,
    required this.categoryId,
    required this.amountMinor,
    required this.accountId,
    required this.dayOfMonth,
    this.paidTo,
    this.note,
    this.isActive = true,
  });

  final String id;
  final String branchId;
  final String categoryId;
  final int amountMinor;
  final String accountId;

  /// 1–28, or 0 for the last day of the month.
  final int dayOfMonth;
  final String? paidTo;
  final String? note;
  final bool isActive;

  ExpenseTemplate copyWith({
    String? categoryId,
    int? amountMinor,
    String? accountId,
    int? dayOfMonth,
    String? paidTo,
    String? note,
    bool? isActive,
  }) => ExpenseTemplate(
    id: id,
    branchId: branchId,
    categoryId: categoryId ?? this.categoryId,
    amountMinor: amountMinor ?? this.amountMinor,
    accountId: accountId ?? this.accountId,
    dayOfMonth: dayOfMonth ?? this.dayOfMonth,
    paidTo: paidTo ?? this.paidTo,
    note: note ?? this.note,
    isActive: isActive ?? this.isActive,
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    branchId,
    categoryId,
    amountMinor,
    accountId,
    dayOfMonth,
    paidTo,
    note,
    isActive,
  ];
}

/// A money account an expense can be paid from (drawer, safe, bank, owner, wallet).
class ExpenseAccount extends Equatable {
  const ExpenseAccount({
    required this.id,
    required this.kind,
    required this.name,
    this.deviceId,
    this.branchId,
  });

  final String id;

  /// `drawer`, `safe`, `bank`, `owner` or `wallet`.
  final String kind;
  final String name;
  final String? deviceId;
  final String? branchId;

  bool get isDrawer => kind == 'drawer';

  @override
  List<Object?> get props => <Object?>[id, kind, name, deviceId, branchId];
}

/// What the person typed, before it is saved.
class ExpenseDraft extends Equatable {
  const ExpenseDraft({
    this.categoryId,
    this.amountMinor = 0,
    this.accountId,
    this.spentAt,
    this.paidTo = '',
    this.note = '',
    this.reference = '',
    this.doctorId,
    this.vatMinor,
    this.supplierTaxNo = '',
    this.templateId,
    this.photoLocalPath,
    this.invoiceLineId,
    this.vendorId,
    this.paysVendor = false,
  });

  final String? categoryId;
  final int amountMinor;
  final String? accountId;

  /// Null means today.
  final DateTime? spentAt;
  final String paidTo;
  final String note;
  final String reference;
  final String? doctorId;
  final int? vatMinor;
  final String supplierTaxNo;
  final String? templateId;

  /// A shrunk photo on this PC, waiting to be saved with the expense.
  final String? photoLocalPath;

  /// A lab bill's patient and service (specs/015 T028): the line its cost is taken from.
  final String? invoiceLineId;

  /// The outside party the expense is for, and whether it pays down what the clinic owes them.
  final String? vendorId;
  final bool paysVendor;

  ExpenseDraft copyWith({
    String? categoryId,
    int? amountMinor,
    String? accountId,
    DateTime? spentAt,
    bool clearSpentAt = false,
    String? paidTo,
    String? note,
    String? reference,
    String? doctorId,
    bool clearDoctor = false,
    int? vatMinor,
    bool clearVat = false,
    String? supplierTaxNo,
    String? templateId,
    String? photoLocalPath,
    bool clearPhoto = false,
    String? invoiceLineId,
    bool clearLine = false,
    String? vendorId,
    bool clearVendor = false,
    bool? paysVendor,
  }) => ExpenseDraft(
    categoryId: categoryId ?? this.categoryId,
    amountMinor: amountMinor ?? this.amountMinor,
    accountId: accountId ?? this.accountId,
    spentAt: clearSpentAt ? null : (spentAt ?? this.spentAt),
    paidTo: paidTo ?? this.paidTo,
    note: note ?? this.note,
    reference: reference ?? this.reference,
    doctorId: clearDoctor ? null : (doctorId ?? this.doctorId),
    vatMinor: clearVat ? null : (vatMinor ?? this.vatMinor),
    supplierTaxNo: supplierTaxNo ?? this.supplierTaxNo,
    templateId: templateId ?? this.templateId,
    photoLocalPath: clearPhoto ? null : (photoLocalPath ?? this.photoLocalPath),
    invoiceLineId: clearLine ? null : (invoiceLineId ?? this.invoiceLineId),
    vendorId: clearVendor ? null : (vendorId ?? this.vendorId),
    paysVendor: clearVendor ? false : (paysVendor ?? this.paysVendor),
  );

  @override
  List<Object?> get props => <Object?>[
    categoryId,
    amountMinor,
    accountId,
    spentAt,
    paidTo,
    note,
    reference,
    doctorId,
    vatMinor,
    supplierTaxNo,
    templateId,
    photoLocalPath,
    invoiceLineId,
    vendorId,
    paysVendor,
  ];
}

/// The month at a glance (specs/014 US5): income − expenses = net.
class MonthSummary extends Equatable {
  const MonthSummary({
    required this.month,
    this.paymentsMinor = 0,
    this.refundsMinor = 0,
    this.byCategory = const <String, int>{},
    this.vatMinor = 0,
    this.doctorsMinor = 0,
    this.previous,
  });

  /// The first day of the month.
  final DateTime month;
  final int paymentsMinor;

  /// Refunds, as a positive number.
  final int refundsMinor;

  /// Category id → net expenses (reversals already taken off).
  final Map<String, int> byCategory;
  final int vatMinor;

  /// Doctors' shares and fixed parts earned in the month (specs/015 T056).
  final int doctorsMinor;
  final MonthSummary? previous;

  int get incomeMinor => paymentsMinor - refundsMinor;

  int get expensesMinor => byCategory.values.fold<int>(0, (int a, int b) => a + b);

  /// Income − expenses − doctors' shares.
  int get netMinor => incomeMinor - expensesMinor - doctorsMinor;

  @override
  List<Object?> get props => <Object?>[
    month,
    paymentsMinor,
    refundsMinor,
    byCategory,
    vatMinor,
    doctorsMinor,
    previous,
  ];
}
