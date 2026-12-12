import 'package:equatable/equatable.dart';

/// What kind of outside party a vendor is.
enum VendorKind {
  lab('lab'),
  supplier('supplier'),
  service('service'),
  other('other');

  const VendorKind(this.wire);

  final String wire;

  static VendorKind parse(Object? v) =>
      values.where((VendorKind k) => k.wire == v).firstOrNull ?? other;

  /// The preset expense item a new vendor of this kind is paid under.
  String? get presetCategory => switch (this) {
    lab => 'lab',
    supplier => 'medical_materials',
    service => 'maintenance',
    other => null,
  };
}

/// An outside party the clinic deals with: a dental lab, a materials supplier, a service company.
class Vendor extends Equatable {
  const Vendor({
    required this.id,
    required this.name,
    this.kind = VendorKind.supplier,
    this.phone = '',
    this.phone2 = '',
    this.address = '',
    this.taxNo = '',
    this.notes = '',
    this.defaultCategoryId,
    this.isActive = true,
  });

  static const int maxName = 80;
  static const int maxPhone = 40;
  static const int maxAddress = 200;
  static const int maxTaxNo = 30;
  static const int maxNotes = 500;

  final String id;
  final String name;
  final VendorKind kind;
  final String phone;
  final String phone2;
  final String address;
  final String taxNo;
  final String notes;

  /// The expense item a payment to this vendor is filed under unless the person picks another.
  final String? defaultCategoryId;
  final bool isActive;

  bool get isLab => kind == VendorKind.lab;

  Vendor copyWith({
    String? name,
    VendorKind? kind,
    String? phone,
    String? phone2,
    String? address,
    String? taxNo,
    String? notes,
    String? Function()? defaultCategoryId,
    bool? isActive,
  }) => Vendor(
    id: id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    phone: phone ?? this.phone,
    phone2: phone2 ?? this.phone2,
    address: address ?? this.address,
    taxNo: taxNo ?? this.taxNo,
    notes: notes ?? this.notes,
    defaultCategoryId: defaultCategoryId == null ? this.defaultCategoryId : defaultCategoryId(),
    isActive: isActive ?? this.isActive,
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    kind,
    phone,
    phone2,
    address,
    taxNo,
    notes,
    defaultCategoryId,
    isActive,
  ];
}

/// A bill a vendor sent on account (not paid when it was recorded). Insert-only: a mistake is a second
/// row with the negative amount.
class VendorBill extends Equatable {
  const VendorBill({
    required this.id,
    required this.vendorId,
    required this.branchId,
    required this.amountMinor,
    required this.billedOn,
    required this.createdAt,
    this.dueOn,
    this.reference,
    this.note,
    this.categoryId,
    this.doctorId,
    this.contactId,
    this.invoiceLineId,
    this.photoPath,
    this.photoWaiting = false,
    this.reversesBillId,
    this.reason,
    this.reversedBy,
    this.createdBy,
    this.createdByName = '',
  });

  final String id;
  final String vendorId;
  final String branchId;

  /// Minor units; negative only for a reversal.
  final int amountMinor;

  /// The day on the vendor's bill (`yyyy-MM-dd`).
  final String billedOn;
  final DateTime createdAt;
  final String? dueOn;
  final String? reference;
  final String? note;
  final String? categoryId;
  final String? doctorId;
  final String? contactId;

  /// A lab case: the patient's service whose cost this bill is.
  final String? invoiceLineId;
  final String? photoPath;
  final bool photoWaiting;
  final String? reversesBillId;
  final String? reason;

  /// The id of the row that reverses this one, when there is one.
  final String? reversedBy;
  final String? createdBy;
  final String createdByName;

  bool get isReversal => reversesBillId != null;

  bool get isReversed => reversedBy != null;

  @override
  List<Object?> get props => <Object?>[
    id,
    vendorId,
    branchId,
    amountMinor,
    billedOn,
    createdAt,
    dueOn,
    reference,
    note,
    categoryId,
    doctorId,
    contactId,
    invoiceLineId,
    photoPath,
    photoWaiting,
    reversesBillId,
    reason,
    reversedBy,
    createdBy,
    createdByName,
  ];
}

/// What the person typed for a new bill, before it is saved.
class VendorBillDraft extends Equatable {
  const VendorBillDraft({
    required this.vendorId,
    this.amountMinor = 0,
    this.billedOn,
    this.dueOn,
    this.reference = '',
    this.note = '',
    this.categoryId,
    this.doctorId,
    this.invoiceLineId,
    this.photoLocalPath,
  });

  static const int maxReference = 40;
  static const int maxNote = 300;

  final String vendorId;
  final int amountMinor;

  /// Null means today.
  final DateTime? billedOn;
  final DateTime? dueOn;
  final String reference;
  final String note;
  final String? categoryId;
  final String? doctorId;
  final String? invoiceLineId;

  /// A compressed picture or a PDF kept on this PC, waiting to be saved with the bill.
  final String? photoLocalPath;

  VendorBillDraft copyWith({
    int? amountMinor,
    DateTime? Function()? billedOn,
    DateTime? Function()? dueOn,
    String? reference,
    String? note,
    String? Function()? categoryId,
    String? Function()? doctorId,
    String? Function()? invoiceLineId,
    String? Function()? photoLocalPath,
  }) => VendorBillDraft(
    vendorId: vendorId,
    amountMinor: amountMinor ?? this.amountMinor,
    billedOn: billedOn == null ? this.billedOn : billedOn(),
    dueOn: dueOn == null ? this.dueOn : dueOn(),
    reference: reference ?? this.reference,
    note: note ?? this.note,
    categoryId: categoryId == null ? this.categoryId : categoryId(),
    doctorId: doctorId == null ? this.doctorId : doctorId(),
    invoiceLineId: invoiceLineId == null ? this.invoiceLineId : invoiceLineId(),
    photoLocalPath: photoLocalPath == null ? this.photoLocalPath : photoLocalPath(),
  );

  @override
  List<Object?> get props => <Object?>[
    vendorId,
    amountMinor,
    billedOn,
    dueOn,
    reference,
    note,
    categoryId,
    doctorId,
    invoiceLineId,
    photoLocalPath,
  ];
}

/// Money paid to a vendor (an expense that names them).
class VendorPayment extends Equatable {
  const VendorPayment({
    required this.id,
    required this.vendorId,
    required this.amountMinor,
    required this.spentAt,
    required this.createdAt,
    required this.paysBalance,
    this.accountName = '',
    this.reference,
    this.note,
    this.hasPhoto = false,
    this.isReversal = false,
  });

  final String id;
  final String vendorId;

  /// Minor units; negative for a reversal.
  final int amountMinor;
  final String spentAt;
  final DateTime createdAt;

  /// True: it pays down what the clinic owes. False: bought and paid on the spot (never owed).
  final bool paysBalance;
  final String accountName;

  /// Starts an [accountName] that is only the account's kind (`owner`, `bank`…): the screen translates it.
  static const String kindMarker = '@kind:';
  final String? reference;
  final String? note;
  final bool hasPhoto;
  final bool isReversal;

  @override
  List<Object?> get props => <Object?>[
    id,
    vendorId,
    amountMinor,
    spentAt,
    createdAt,
    paysBalance,
    accountName,
    reference,
    note,
    hasPhoto,
    isReversal,
  ];
}

/// One vendor's money at a glance.
class VendorTotals extends Equatable {
  const VendorTotals({
    this.billedMinor = 0,
    this.paidMinor = 0,
    this.boughtMinor = 0,
    this.oldestUnpaidOn,
    this.lastOn,
  });

  /// Bills on account (reversals taken off).
  final int billedMinor;

  /// Payments against the account (reversals taken off).
  final int paidMinor;

  /// Bought and paid on the spot (never owed).
  final int boughtMinor;

  /// The day of the oldest bill that is not fully paid yet (oldest bills are paid first).
  final String? oldestUnpaidOn;

  /// The last day anything happened with this vendor.
  final String? lastOn;

  /// What the clinic owes (negative: the clinic paid ahead).
  int get owedMinor => billedMinor - paidMinor;

  /// Everything the clinic spent with this vendor, paid or not.
  int get volumeMinor => billedMinor + boughtMinor;

  @override
  List<Object?> get props => <Object?>[billedMinor, paidMinor, boughtMinor, oldestUnpaidOn, lastOn];
}
