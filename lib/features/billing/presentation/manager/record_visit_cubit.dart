import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';

/// Who and what the sheet is for.
class RecordVisitArgs extends Equatable {
  const RecordVisitArgs({
    required this.contactId,
    required this.patientName,
    required this.doctorId,
    required this.branchId,
    required this.currency,
    this.appointmentId,
    this.bookedItemId,
  });

  final String contactId;
  final String patientName;
  final String doctorId;
  final String branchId;

  /// The clinic currency code (`EGP`).
  final String currency;
  final String? appointmentId;

  /// The service booked, ticked at the start.
  final String? bookedItemId;

  @override
  List<Object?> get props => <Object?>[
    contactId,
    patientName,
    doctorId,
    branchId,
    currency,
    appointmentId,
    bookedItemId,
  ];
}

/// A service ticked for the visit. [unitMinor] null means a price still has to be typed.
class LineDraft extends Equatable {
  const LineDraft({
    required this.service,
    this.qty = 1,
    this.listMinor,
    this.unitMinor,
    this.priceLoaded = false,
    this.discount,
    this.discountReasonCode,
    this.discountReasonText,
    this.site = '',
  });

  final ServiceEntity service;
  final int qty;
  final int? listMinor;
  final int? unitMinor;
  final bool priceLoaded;
  final DiscountSpec? discount;
  final String? discountReasonCode;
  final String? discountReasonText;

  /// A tooth number or body part (max 40 characters), printed with the service.
  final String site;

  int get baseMinor => (unitMinor ?? 0) * qty;
  bool get needsPrice => priceLoaded && unitMinor == null;

  LineDraft copyWith({
    int? qty,
    int? unitMinor,
    bool clearUnit = false,
    int? listMinor,
    bool? priceLoaded,
    DiscountSpec? discount,
    bool clearDiscount = false,
    String? discountReasonCode,
    String? discountReasonText,
    String? site,
  }) => LineDraft(
    service: service,
    qty: qty ?? this.qty,
    listMinor: listMinor ?? this.listMinor,
    unitMinor: clearUnit ? null : (unitMinor ?? this.unitMinor),
    priceLoaded: priceLoaded ?? this.priceLoaded,
    discount: clearDiscount ? null : (discount ?? this.discount),
    discountReasonCode: clearDiscount ? null : (discountReasonCode ?? this.discountReasonCode),
    discountReasonText: clearDiscount ? null : (discountReasonText ?? this.discountReasonText),
    site: site ?? this.site,
  );

  @override
  List<Object?> get props => <Object?>[
    service,
    qty,
    listMinor,
    unitMinor,
    priceLoaded,
    discount,
    discountReasonCode,
    discountReasonText,
    site,
  ];
}

class RecordVisitState extends Equatable {
  const RecordVisitState({
    this.offered = const <ServiceEntity>[],
    this.servicesLoaded = false,
    this.methods = const <PaymentMethodEntity>[],
    this.picked = const <LineDraft>[],
    this.query = '',
    this.balance = const PatientBalance(0),
    this.methodId,
    this.reference = '',
    this.amountMinor,
    this.useCredit = false,
    this.invoiceDiscount,
    this.invoiceDiscountReasonCode,
    this.invoiceDiscountReasonText,
    this.maxDiscountPct,
    this.roundMinor = 100,
    this.rules = const ClinicRules(),
    this.diagnoses = const <({String id, String name})>[],
    this.pickedDiagnoses = const <String>{},
    this.saving = false,
    this.failure,
    this.result,
  });

  final List<ServiceEntity> offered;
  final bool servicesLoaded;
  final List<PaymentMethodEntity> methods;
  final List<LineDraft> picked;
  final String query;
  final PatientBalance balance;
  final String? methodId;
  final String reference;

  /// What the receptionist typed; null means "everything that is owed".
  final int? amountMinor;
  final bool useCredit;
  final DiscountSpec? invoiceDiscount;
  final String? invoiceDiscountReasonCode;
  final String? invoiceDiscountReasonText;

  /// The acting member's discount limit in percent; null = no limit.
  final int? maxDiscountPct;
  final int roundMinor;
  final ClinicRules rules;
  final List<({String id, String name})> diagnoses;
  final Set<String> pickedDiagnoses;
  final bool saving;
  final Failure? failure;
  final RecordVisitResult? result;

  /// Prices, line discounts and the invoice discount worked out exactly (research R5).
  InvoiceResult get bill => DiscountMath.apply(
    <LineInput>[
      for (final LineDraft l in picked)
        LineInput(qty: l.qty, unitMinor: l.unitMinor ?? 0, discount: l.discount),
    ],
    invoiceDiscount,
    roundMinor: roundMinor,
  );

  int get subtotalMinor => bill.totalMinor;
  int get grossMinor => bill.subtotalMinor;
  int get discountMinor => bill.lineDiscountMinor + bill.invoiceDiscountMinor;

  bool get overLimit => !DiscountMath.withinLimit(
    subtotalMinor: grossMinor,
    totalDiscountMinor: discountMinor,
    maxPct: maxDiscountPct,
  );

  bool get discountMissingReason =>
      picked.any((LineDraft l) => l.discount != null && (l.discountReasonCode ?? '').isEmpty) ||
      (invoiceDiscount != null && (invoiceDiscountReasonCode ?? '').isEmpty);

  bool get hasMissingPrice => picked.any((LineDraft l) => l.unitMinor == null);

  /// Credit that can be used on this visit.
  int get creditUsableMinor =>
      useCredit ? (balance.creditMinor < subtotalMinor ? balance.creditMinor : subtotalMinor) : 0;

  /// What is owed after credit.
  int get dueMinor => subtotalMinor - creditUsableMinor;

  /// What will be taken now: the typed amount, or everything owed.
  int get payMinor => amountMinor ?? dueMinor;

  PaymentMethodEntity? get method {
    for (final PaymentMethodEntity m in methods) {
      if (m.id == methodId) {
        return m;
      }
    }
    return null;
  }

  RecordVisitState copyWith({
    List<ServiceEntity>? offered,
    bool? servicesLoaded,
    List<PaymentMethodEntity>? methods,
    List<LineDraft>? picked,
    String? query,
    PatientBalance? balance,
    String? methodId,
    String? reference,
    int? amountMinor,
    bool clearAmount = false,
    bool? useCredit,
    DiscountSpec? invoiceDiscount,
    bool clearInvoiceDiscount = false,
    String? invoiceDiscountReasonCode,
    String? invoiceDiscountReasonText,
    int? maxDiscountPct,
    int? roundMinor,
    ClinicRules? rules,
    List<({String id, String name})>? diagnoses,
    Set<String>? pickedDiagnoses,
    bool? saving,
    Failure? failure,
    bool clearFailure = false,
    RecordVisitResult? result,
  }) => RecordVisitState(
    offered: offered ?? this.offered,
    servicesLoaded: servicesLoaded ?? this.servicesLoaded,
    methods: methods ?? this.methods,
    picked: picked ?? this.picked,
    query: query ?? this.query,
    balance: balance ?? this.balance,
    methodId: methodId ?? this.methodId,
    reference: reference ?? this.reference,
    amountMinor: clearAmount ? null : (amountMinor ?? this.amountMinor),
    useCredit: useCredit ?? this.useCredit,
    invoiceDiscount: clearInvoiceDiscount ? null : (invoiceDiscount ?? this.invoiceDiscount),
    invoiceDiscountReasonCode: clearInvoiceDiscount
        ? null
        : (invoiceDiscountReasonCode ?? this.invoiceDiscountReasonCode),
    invoiceDiscountReasonText: clearInvoiceDiscount
        ? null
        : (invoiceDiscountReasonText ?? this.invoiceDiscountReasonText),
    maxDiscountPct: maxDiscountPct ?? this.maxDiscountPct,
    roundMinor: roundMinor ?? this.roundMinor,
    rules: rules ?? this.rules,
    diagnoses: diagnoses ?? this.diagnoses,
    pickedDiagnoses: pickedDiagnoses ?? this.pickedDiagnoses,
    saving: saving ?? this.saving,
    failure: clearFailure ? null : (failure ?? this.failure),
    result: result ?? this.result,
  );

  @override
  List<Object?> get props => <Object?>[
    offered,
    servicesLoaded,
    methods,
    picked,
    query,
    balance,
    methodId,
    reference,
    amountMinor,
    useCredit,
    invoiceDiscount,
    invoiceDiscountReasonCode,
    invoiceDiscountReasonText,
    maxDiscountPct,
    roundMinor,
    rules,
    diagnoses,
    pickedDiagnoses,
    saving,
    failure,
    result,
  ];
}

/// The record-and-collect sheet's logic (specs/005 research R12): tick services, see and adjust prices,
/// choose how much is taken and how, and save everything in one step.
class RecordVisitCubit extends Cubit<RecordVisitState> {
  RecordVisitCubit({
    required this.args,
    required this.member,
    required int roundMinor,
    required WatchOfferedServicesUsecase watchOffered,
    required WatchClinicRulesUsecase watchRules,
    required LoadDiscountLimitUsecase loadLimit,
    required WatchDiagnosesUsecase watchDiagnoses,
    required WatchPaymentMethodsUsecase watchMethods,
    required WatchPatientBalanceUsecase watchBalance,
    required this.resolvePrice,
    required this.record,
  }) : super(RecordVisitState(roundMinor: roundMinor)) {
    unawaited(
      loadLimit(params: const NoParams()).then(
        (Either<Failure, int?> r) =>
            r.fold((_) {}, (int? v) => _emit(state.copyWith(maxDiscountPct: v))),
      ),
    );
    _subs
      ..add(
        watchDiagnoses(params: const NoParams()).listen((
          Either<Failure, List<({String id, String name})>> r,
        ) {
          r.fold(
            (_) {},
            (List<({String id, String name})> v) => _emit(state.copyWith(diagnoses: v)),
          );
        }),
      )
      ..add(
        watchRules(params: const NoParams()).listen((Either<Failure, ClinicRules> r) {
          r.fold((_) {}, (ClinicRules v) => _emit(state.copyWith(rules: v)));
        }),
      )
      ..add(
        watchOffered(params: args.doctorId).listen((Either<Failure, List<ServiceEntity>> r) {
          r.fold((Failure f) => _emit(state.copyWith(failure: f, servicesLoaded: true)), (
            List<ServiceEntity> s,
          ) {
            final List<ServiceEntity> active = s.where((ServiceEntity x) => x.isActive).toList();
            _emit(state.copyWith(offered: active, servicesLoaded: true));
            _tickBooked(active);
          });
        }),
      )
      ..add(
        watchMethods(params: const NoParams()).listen((
          Either<Failure, List<PaymentMethodEntity>> r,
        ) {
          r.fold((_) {}, (List<PaymentMethodEntity> m) {
            final List<PaymentMethodEntity> active = m
                .where((PaymentMethodEntity x) => x.isActive)
                .toList();
            final String? keep =
                state.methodId != null &&
                    active.any((PaymentMethodEntity x) => x.id == state.methodId)
                ? state.methodId
                : (active.isEmpty ? null : active.first.id);
            _emit(state.copyWith(methods: active, methodId: keep));
          });
        }),
      )
      ..add(
        watchBalance(params: args.contactId).listen((Either<Failure, PatientBalance> r) {
          r.fold((_) {}, (PatientBalance b) => _emit(state.copyWith(balance: b)));
        }),
      );
  }

  final RecordVisitArgs args;
  final CurrentMember? member;
  final ResolveListPriceUsecase resolvePrice;
  final RecordVisitAndBillUsecase record;
  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];
  bool _bookedTicked = false;

  void _emit(RecordVisitState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void _tickBooked(List<ServiceEntity> offered) {
    final String? id = args.bookedItemId;
    if (_bookedTicked || id == null) {
      return;
    }
    for (final ServiceEntity s in offered) {
      if (s.id == id) {
        _bookedTicked = true;
        unawaited(toggle(s));
        return;
      }
    }
  }

  List<ServiceEntity> get filtered {
    final String q = SearchNormalizer.normalize(state.query);
    if (q.isEmpty) {
      return state.offered;
    }
    return state.offered
        .where((ServiceEntity s) => SearchNormalizer.normalize(s.name).contains(q))
        .toList();
  }

  void search(String text) => _emit(state.copyWith(query: text));

  bool isPicked(String serviceId) => state.picked.any((LineDraft l) => l.service.id == serviceId);

  /// Ticks or unticks a service; a newly ticked one gets its list price.
  Future<void> toggle(ServiceEntity s) async {
    if (isPicked(s.id)) {
      _emit(
        state.copyWith(
          picked: state.picked.where((LineDraft l) => l.service.id != s.id).toList(),
          clearAmount: true,
        ),
      );
      return;
    }
    _emit(
      state.copyWith(
        picked: <LineDraft>[
          ...state.picked,
          LineDraft(service: s),
        ],
        clearAmount: true,
        clearFailure: true,
      ),
    );
    final Either<Failure, ListPrice> price = await resolvePrice(
      params: ListPriceParams(itemId: s.id, doctorId: args.doctorId, branchId: args.branchId),
    );
    final int? list = price.fold((_) => null, (ListPrice p) => p.minor);
    _update(
      s.id,
      (LineDraft l) => LineDraft(
        service: l.service,
        qty: l.qty,
        listMinor: list,
        unitMinor: l.unitMinor ?? list,
        priceLoaded: true,
      ),
    );
  }

  void _update(String serviceId, LineDraft Function(LineDraft) change) {
    _emit(
      state.copyWith(
        picked: <LineDraft>[
          for (final LineDraft l in state.picked) l.service.id == serviceId ? change(l) : l,
        ],
        clearAmount: true,
      ),
    );
  }

  void setQty(String serviceId, int qty) {
    final int q = qty.clamp(1, 99);
    _update(serviceId, (LineDraft l) => l.copyWith(qty: q));
  }

  /// The price charged for one; null clears it (a price must be typed).
  void setUnitPrice(String serviceId, int? minor) {
    _update(
      serviceId,
      (LineDraft l) => minor == null ? l.copyWith(clearUnit: true) : l.copyWith(unitMinor: minor),
    );
  }

  /// A discount on one service (null removes it).
  void setLineDiscount(
    String serviceId,
    DiscountSpec? spec, {
    String? reasonCode,
    String? reasonText,
  }) {
    _update(
      serviceId,
      (LineDraft l) => spec == null
          ? l.copyWith(clearDiscount: true)
          : l.copyWith(
              discount: spec,
              discountReasonCode: reasonCode,
              discountReasonText: reasonText,
            ),
    );
  }

  /// A discount on the whole invoice (null removes it).
  void setInvoiceDiscount(DiscountSpec? spec, {String? reasonCode, String? reasonText}) {
    _emit(
      spec == null
          ? state.copyWith(clearInvoiceDiscount: true, clearAmount: true)
          : state.copyWith(
              invoiceDiscount: spec,
              invoiceDiscountReasonCode: reasonCode,
              invoiceDiscountReasonText: reasonText,
              clearAmount: true,
            ),
    );
  }

  void setSite(String serviceId, String text) =>
      _update(serviceId, (LineDraft l) => l.copyWith(site: text));

  void toggleDiagnosis(String id) {
    final Set<String> next = <String>{...state.pickedDiagnoses};
    if (!next.remove(id)) {
      next.add(id);
    }
    _emit(state.copyWith(pickedDiagnoses: next));
  }

  void setAmount(int? minor) =>
      _emit(state.copyWith(amountMinor: minor, clearAmount: minor == null));

  void setMethod(String id) => _emit(state.copyWith(methodId: id));

  void setReference(String text) => _emit(state.copyWith(reference: text));

  void setUseCredit(bool on) => _emit(state.copyWith(useCredit: on, clearAmount: true));

  bool get canSave =>
      state.picked.isNotEmpty &&
      !state.hasMissingPrice &&
      !state.saving &&
      state.servicesLoaded &&
      !state.overLimit &&
      !state.picked.any((LineDraft l) => l.site.trim().length > 40) &&
      !state.discountMissingReason;

  /// Saves the visit, the invoice and (when [collect]) the payment. Returns the result, or null when
  /// refused (the reason is in `state.failure`).
  Future<RecordVisitResult?> save({required bool collect}) async {
    if (!canSave) {
      return null;
    }
    final int pay = collect ? state.payMinor : 0;
    final int credit = collect ? state.creditUsableMinor : 0;
    final bool takes = (pay > 0 || credit > 0) && state.methodId != null;
    _emit(state.copyWith(saving: true, clearFailure: true));
    final Either<Failure, RecordVisitResult> r = await record(
      params: (
        member: member,
        params: RecordVisitParams(
          contactId: args.contactId,
          doctorId: args.doctorId,
          branchId: args.branchId,
          appointmentId: args.appointmentId,
          diagnosisItemIds: state.pickedDiagnoses.toList(),
          roundMinor: state.roundMinor,
          invoiceDiscount: state.invoiceDiscount,
          invoiceDiscountReasonCode: state.invoiceDiscountReasonCode,
          invoiceDiscountReasonText: state.invoiceDiscountReasonText,
          lines: <VisitLineParams>[
            for (final LineDraft l in state.picked)
              VisitLineParams(
                itemId: l.service.id,
                description: l.service.name,
                qty: l.qty,
                unitPriceMinor: l.unitMinor!,
                listPriceMinor: l.listMinor,
                site: l.site.trim().isEmpty ? null : l.site.trim(),
                discount: l.discount,
                discountReasonCode: l.discountReasonCode,
                discountReasonText: l.discountReasonText,
              ),
          ],
          collect: collect && takes
              ? CollectPart(
                  amountMinor: pay,
                  methodId: state.methodId!,
                  reference: state.reference,
                  useCreditMinor: credit,
                )
              : null,
        ),
      ),
    );
    return r.fold(
      (Failure f) {
        _emit(state.copyWith(saving: false, failure: f));
        return null;
      },
      (RecordVisitResult v) {
        _emit(state.copyWith(saving: false, result: v));
        return v;
      },
    );
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<dynamic> s in _subs) {
      unawaited(s.cancel());
    }
    return super.close();
  }
}
