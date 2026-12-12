import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/files/upload_queue.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/expenses_repo.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendors_usecases.dart';
import 'package:uuid/uuid.dart';

class ExpenseFormState extends Equatable {
  const ExpenseFormState({
    this.loaded = false,
    this.categories = const <ExpenseCategory>[],
    this.accounts = const <ExpenseAccount>[],
    this.thisDrawerId,
    this.openDayId,
    this.recordVat = false,
    this.doctors = const <DoctorEntity>[],
    this.payees = const <String>[],
    this.vendors = const <Vendor>[],
    this.vendorTotals = const <String, VendorTotals>{},
    this.draft = const ExpenseDraft(),
    this.useAmountFromNow = false,
    this.approvalId,
    this.approvedMinor = 0,
    this.busy = false,
    this.failure,
    this.savedId,
  });

  /// The accounts were read (until then Save waits).
  final bool loaded;

  /// The items offered: those in use, and the template's own even when it was turned off.
  final List<ExpenseCategory> categories;

  /// The accounts this member may pay from (never another PC's drawer).
  final List<ExpenseAccount> accounts;
  final String? thisDrawerId;

  /// This PC's open cash day, or null when the drawer is closed.
  final String? openDayId;
  final bool recordVat;
  final List<DoctorEntity> doctors;

  /// The last names expenses were paid to.
  final List<String> payees;

  /// The clinic's active vendors (and the chosen one even when turned off).
  final List<Vendor> vendors;

  /// What each vendor is owed, from this PC's data.
  final Map<String, VendorTotals> vendorTotals;
  final ExpenseDraft draft;
  final bool useAmountFromNow;
  final String? approvalId;

  /// The amount the approval covers.
  final int approvedMinor;
  final bool busy;
  final Failure? failure;
  final String? savedId;

  Vendor? get vendor => vendors.where((Vendor v) => v.id == draft.vendorId).firstOrNull;

  ExpenseAccount? get account =>
      accounts.where((ExpenseAccount a) => a.id == draft.accountId).firstOrNull;

  bool get drawer => account?.isDrawer ?? false;

  ExpenseFormState copyWith({
    bool? loaded,
    List<ExpenseCategory>? categories,
    List<ExpenseAccount>? accounts,
    String? Function()? thisDrawerId,
    String? Function()? openDayId,
    bool? recordVat,
    List<DoctorEntity>? doctors,
    List<String>? payees,
    List<Vendor>? vendors,
    Map<String, VendorTotals>? vendorTotals,
    ExpenseDraft? draft,
    bool? useAmountFromNow,
    String? Function()? approvalId,
    int? approvedMinor,
    bool? busy,
    Failure? Function()? failure,
    String? savedId,
  }) => ExpenseFormState(
    loaded: loaded ?? this.loaded,
    categories: categories ?? this.categories,
    accounts: accounts ?? this.accounts,
    thisDrawerId: thisDrawerId == null ? this.thisDrawerId : thisDrawerId(),
    openDayId: openDayId == null ? this.openDayId : openDayId(),
    recordVat: recordVat ?? this.recordVat,
    doctors: doctors ?? this.doctors,
    payees: payees ?? this.payees,
    vendors: vendors ?? this.vendors,
    vendorTotals: vendorTotals ?? this.vendorTotals,
    draft: draft ?? this.draft,
    useAmountFromNow: useAmountFromNow ?? this.useAmountFromNow,
    approvalId: approvalId == null ? this.approvalId : approvalId(),
    approvedMinor: approvedMinor ?? this.approvedMinor,
    busy: busy ?? this.busy,
    failure: failure == null ? this.failure : failure(),
    savedId: savedId ?? this.savedId,
  );

  @override
  List<Object?> get props => <Object?>[
    loaded,
    categories,
    accounts,
    thisDrawerId,
    openDayId,
    recordVat,
    doctors,
    payees,
    vendors,
    vendorTotals,
    draft,
    useAmountFromNow,
    approvalId,
    approvedMinor,
    busy,
    failure,
    savedId,
  ];
}

/// The full expense form (specs/014 US3, T022): any allowed account, a date back to the role's limit,
/// a reference, a doctor, VAT when the clinic records it, and a monthly bill's prefill. Saves on this
/// PC at once; the expense id is made first so an approval can name it.
class ExpenseFormCubit extends Cubit<ExpenseFormState> {
  ExpenseFormCubit({
    required this.member,
    required this.branchId,
    required this.deviceId,
    required this.today,
    required this.watchCategories,
    required this.watchAccounts,
    required this.watchOpenDay,
    required this.watchRecordVat,
    required this.watchDoctors,
    required this.recentPayees,
    required this.record,
    required this.saveTemplate,
    this.template,
    this.orgId = '',
    this.uploads,
    this.payVendor,
    this.watchVendors,
    this.watchVendorTotals,
  }) : super(
         ExpenseFormState(
           draft: payVendor != null
               ? ExpenseDraft(
                   categoryId: payVendor.categoryId,
                   amountMinor: payVendor.amountMinor > 0 ? payVendor.amountMinor : 0,
                   paidTo: payVendor.name,
                   vendorId: payVendor.id,
                   paysVendor: true,
                 )
               : template == null
               ? const ExpenseDraft()
               : ExpenseDraft(
                   categoryId: template.categoryId,
                   amountMinor: template.amountMinor,
                   accountId: template.accountId,
                   paidTo: template.paidTo ?? '',
                   note: template.note ?? '',
                   templateId: template.id,
                 ),
         ),
       );

  final CurrentMember? member;
  final String branchId;
  final String deviceId;
  final DateTime today;
  final ExpenseTemplate? template;

  /// Paying a vendor from their statement: who, what is owed, and their usual expense item.
  final ({String id, String name, int amountMinor, String? categoryId})? payVendor;

  /// The clinic, for the bill photo's storage path.
  final String orgId;

  /// Keeps and uploads the bill photo (null: no photos on this PC).
  final UploadQueue? uploads;
  final WatchExpenseCategoriesUsecase watchCategories;
  final WatchExpenseAccountsUsecase watchAccounts;
  final WatchOpenExpenseDayUsecase watchOpenDay;
  final WatchRecordVatUsecase watchRecordVat;
  final WatchDoctorsUsecase watchDoctors;
  final RecentPayeesUsecase recentPayees;
  final RecordExpenseUsecase record;
  final SaveExpenseTemplateUsecase saveTemplate;

  /// The vendors a one-off expense can be linked to (null: no vendor field on this PC).
  final WatchVendorsUsecase? watchVendors;
  final WatchVendorTotalsUsecase? watchVendorTotals;

  /// The id the expense will be saved with (an approval request names it).
  final String expenseId = const Uuid().v4();
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  List<ExpenseAccount> _all = const <ExpenseAccount>[];
  String? _openDrawerId;

  int get daysBack => ExpenseRules.daysBack(member);

  void start() {
    void on<T>(Stream<Either<Failure, T>> s, void Function(T v) apply) {
      _subs.add(
        s.listen(
          (Either<Failure, T> e) =>
              e.fold((Failure f) => _emit(state.copyWith(failure: () => f)), apply),
        ),
      );
    }

    on<List<ExpenseCategory>>(watchCategories(params: const NoParams()), (List<ExpenseCategory> v) {
      _emit(
        state.copyWith(
          categories: <ExpenseCategory>[
            for (final ExpenseCategory c in v)
              if (c.isActive || c.id == template?.categoryId) c,
          ],
        ),
      );
    });
    on<List<ExpenseAccount>>(watchAccounts(params: const NoParams()), (List<ExpenseAccount> v) {
      _all = v;
      _accounts(loaded: true);
    });
    on<({String dayId, String accountId})?>(watchOpenDay(params: const NoParams()), (
      ({String dayId, String accountId})? d,
    ) {
      _openDrawerId = d?.accountId;
      _emit(state.copyWith(openDayId: () => d?.dayId));
      _accounts();
    });
    on<bool>(
      watchRecordVat(params: const NoParams()),
      (bool v) => _emit(state.copyWith(recordVat: v)),
    );
    on<List<DoctorEntity>>(
      watchDoctors(params: const WatchDoctorsParams()),
      (List<DoctorEntity> v) => _emit(state.copyWith(doctors: v)),
    );
    final WatchVendorsUsecase? vendors = watchVendors;
    if (vendors != null) {
      on<List<Vendor>>(vendors(params: const NoParams()), (List<Vendor> v) {
        _emit(
          state.copyWith(
            vendors: <Vendor>[
              for (final Vendor x in v)
                if (x.isActive || x.id == state.draft.vendorId) x,
            ],
          ),
        );
      });
    }
    final WatchVendorTotalsUsecase? totals = watchVendorTotals;
    if (totals != null) {
      on<Map<String, VendorTotals>>(
        totals(params: const NoParams()),
        (Map<String, VendorTotals> v) => _emit(state.copyWith(vendorTotals: v)),
      );
    }
    unawaited(
      recentPayees(params: const NoParams()).then(
        (Either<Failure, List<String>> r) =>
            r.fold((_) {}, (List<String> v) => _emit(state.copyWith(payees: v))),
      ),
    );
  }

  /// The accounts this member may use, with this PC's drawer first; picks a default when needed.
  void _accounts({bool? loaded}) {
    final String? mine =
        _all.where((ExpenseAccount a) => a.isDrawer && a.deviceId == deviceId).firstOrNull?.id ??
        _openDrawerId;
    final List<ExpenseAccount> allowed =
        <ExpenseAccount>[
          for (final ExpenseAccount a in ExpenseRules.accountsFor(
            member,
            _all,
            thisPcDrawerId: mine,
          ))
            if (!a.isDrawer || a.id == mine) a,
        ]..sort(
          (ExpenseAccount a, ExpenseAccount b) =>
              (a.id == mine ? 0 : 1).compareTo(b.id == mine ? 0 : 1),
        );
    final String? chosen = state.draft.accountId;
    final bool keep = chosen != null && allowed.any((ExpenseAccount a) => a.id == chosen);
    final String? pick = keep
        ? chosen
        : (allowed.any((ExpenseAccount a) => a.id == mine) ? mine : allowed.firstOrNull?.id);
    _emit(
      state.copyWith(
        loaded: loaded,
        accounts: allowed,
        thisDrawerId: () => mine,
        draft: pick == null ? state.draft : state.draft.copyWith(accountId: pick),
      ),
    );
  }

  void _emit(ExpenseFormState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void _draft(ExpenseDraft d) => _emit(state.copyWith(draft: d, failure: () => null));

  /// A new item. An item not charged to doctors drops the doctor and the patient's service (the server
  /// drops them too), so an electricity bill can never land on a doctor.
  void setCategory(String id) {
    final bool doctorItem = state.categories.any((ExpenseCategory c) => c.id == id && c.forDoctor);
    _draft(
      state.draft.copyWith(
        categoryId: id,
        clearLine: id != state.draft.categoryId || !doctorItem,
        clearDoctor: !doctorItem,
      ),
    );
  }

  /// A new amount; an approval for a smaller amount no longer covers it.
  void setAmount(int minor) {
    final bool covered = state.approvalId != null && minor <= state.approvedMinor;
    _emit(
      state.copyWith(
        draft: state.draft.copyWith(amountMinor: minor),
        approvalId: covered ? null : () => null,
        failure: () => null,
      ),
    );
  }

  void setAccount(String id) => _draft(state.draft.copyWith(accountId: id));

  void setDate(DateTime? day) =>
      _draft(state.draft.copyWith(spentAt: day, clearSpentAt: day == null));

  /// The patient's service a lab bill is for (null: none). Only a Lab item keeps it.
  void setLinkedLine(String? id) =>
      _draft(state.draft.copyWith(invoiceLineId: id, clearLine: id == null));

  /// The chosen item is charged to doctors (lab work, a doctor's materials): the expense may name a
  /// doctor and the patient's service it is for.
  /// Paying down a vendor's bills never names a doctor or a service: the bill on account already
  /// carries the lab cost to the doctor, so naming it again would charge the doctor twice.
  bool get forDoctor =>
      !payingVendorBills &&
      state.categories.any((ExpenseCategory c) => c.id == state.draft.categoryId && c.forDoctor);

  /// The expense pays what the clinic owes a vendor (not a purchase paid on the spot).
  bool get payingVendorBills => state.draft.vendorId != null && state.draft.paysVendor;

  /// Kept for callers that ask about the Lab item: any item charged to doctors.
  bool get isLab => forDoctor;

  /// Links the expense to a vendor (null: none). A new vendor fills "Paid to" and, when no item is
  /// chosen yet, their usual item; whether it pays their bills follows what is owed to them.
  void setVendor(String? id) {
    if (id == null) {
      _draft(state.draft.copyWith(clearVendor: true));
      return;
    }
    final Vendor? v = state.vendors.where((Vendor x) => x.id == id).firstOrNull;
    final int owed = state.vendorTotals[id]?.owedMinor ?? 0;
    ExpenseDraft d = state.draft.copyWith(vendorId: id, paysVendor: owed > 0);
    if (owed > 0) {
      d = d.copyWith(clearDoctor: true, clearLine: true);
    }
    if (v != null && (d.paidTo.trim().isEmpty || d.paidTo == state.vendor?.name)) {
      d = d.copyWith(paidTo: v.name);
    }
    _draft(d);
    final String? cat = v?.defaultCategoryId;
    if (state.draft.categoryId == null &&
        cat != null &&
        state.categories.any((ExpenseCategory c) => c.id == cat)) {
      setCategory(cat);
    }
  }

  /// True: the payment lowers what the clinic owes the vendor; false: bought and paid on the spot.
  void setPaysVendor(bool v) => _draft(
    v
        ? state.draft.copyWith(paysVendor: true, clearDoctor: true, clearLine: true)
        : state.draft.copyWith(paysVendor: false),
  );

  void setPaidTo(String v) => _draft(state.draft.copyWith(paidTo: v));

  void setNote(String v) => _draft(state.draft.copyWith(note: v));

  void setReference(String v) => _draft(state.draft.copyWith(reference: v));

  void setDoctor(String? id) => _draft(state.draft.copyWith(doctorId: id, clearDoctor: id == null));

  void setVat(int? minor) => _draft(state.draft.copyWith(vatMinor: minor, clearVat: minor == null));

  void setTaxNo(String v) => _draft(state.draft.copyWith(supplierTaxNo: v));

  /// The bill photo kept on this PC (the photo field calls it; null removes it).
  void setPhoto(String? localPath) {
    final String? old = state.draft.photoLocalPath;
    if (old != null && old != localPath) {
      unawaited(uploads?.discard(old));
    }
    _draft(state.draft.copyWith(photoLocalPath: localPath, clearPhoto: localPath == null));
  }

  void setUseAmountFromNow(bool v) => _emit(state.copyWith(useAmountFromNow: v));

  /// The template's amount changes on save only when asked (FR-018).
  bool get amountChanged => template != null && state.draft.amountMinor != template!.amountMinor;

  /// The first thing that stops saving, or null.
  ExpenseProblem? get problem => ExpenseRules.problem(
    state.draft,
    today: today,
    daysBack: daysBack,
    drawer: state.drawer,
    dayOpen: state.openDayId != null,
    recordVat: state.recordVat,
  );

  /// Above the role's limit and not yet approved for this amount.
  bool get needsApproval =>
      ExpenseRules.needsApproval(member, state.draft.amountMinor) &&
      !(state.approvalId != null && state.draft.amountMinor <= state.approvedMinor);

  int? get limitMinor => member?.limits.maxExpenseMinor;

  void setApproval(String id) =>
      _emit(state.copyWith(approvalId: () => id, approvedMinor: state.draft.amountMinor));

  Future<void> save() async {
    if (state.busy || problem != null || needsApproval || !state.loaded) {
      return;
    }
    _emit(state.copyWith(busy: true, failure: () => null));
    final ExpenseDraft base = forDoctor
        ? state.draft
        : state.draft.copyWith(clearDoctor: true, clearLine: true);
    final ExpenseDraft d = state.recordVat
        ? base
        : base.copyWith(clearVat: true, supplierTaxNo: '');
    final String? local = uploads == null || orgId.isEmpty ? null : d.photoLocalPath;
    final String? photoPath = local == null
        ? null
        : UploadQueue.expensePhotoPath(orgId, expenseId, localPath: local);
    final Either<Failure, String> r = await record(
      params: RecordExpenseParams(
        id: expenseId,
        draft: d,
        branchId: state.account?.branchId ?? branchId,
        accountIsDrawer: state.drawer,
        cashDayId: state.drawer ? state.openDayId : null,
        approvalId: state.approvalId,
        photoPath: photoPath,
        photoLocalPath: local,
      ),
    );
    await r.fold((Failure f) async => _emit(state.copyWith(busy: false, failure: () => f)), (
      String id,
    ) async {
      if (local != null && photoPath != null) {
        uploads!.kick();
      }
      final ExpenseTemplate? t = template;
      if (t != null && state.useAmountFromNow && amountChanged) {
        await saveTemplate(params: t.copyWith(amountMinor: d.amountMinor));
      }
      _emit(
        state.copyWith(busy: false, savedId: id, draft: state.draft.copyWith(clearPhoto: true)),
      );
    });
  }

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    // A photo taken but never saved is not left on the PC.
    final String? left = state.draft.photoLocalPath;
    if (left != null) {
      unawaited(uploads?.discard(left));
    }
    return super.close();
  }
}
