import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/dental_scope.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_tooth_chart.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/entry_service.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/treatment_plans/data/plan_visit_ticks.dart';
import 'package:uuid/uuid.dart';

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
    this.checkout,
    this.oldDuesDefault = false,
    this.recorded = const <RecordedService>[],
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

  /// The doctor's follow-up rule and specialty; null hides the follow-up block.
  final CheckoutFollowUp? checkout;

  /// What the patient owes from earlier visits starts ticked for today's payment (clinic setting).
  final bool oldDuesDefault;

  /// The services the doctor already recorded on this visit: ticked at the start instead of the entry
  /// service, so reception bills what was done.
  final List<RecordedService> recorded;

  @override
  List<Object?> get props => <Object?>[
    contactId,
    patientName,
    doctorId,
    branchId,
    currency,
    appointmentId,
    bookedItemId,
    checkout,
    oldDuesDefault,
    recorded,
  ];
}

/// A service already billed for this appointment (at arrival, or at an earlier checkout). It is shown
/// read-only and sent again with the visit so it is never billed twice (specs/005 R11).
class AlreadyBilled extends Equatable {
  const AlreadyBilled({required this.line, required this.paid});

  final InvoiceLineEntity line;

  /// Its invoice is fully paid.
  final bool paid;

  @override
  List<Object?> get props => <Object?>[line, paid];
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
    this.assistantId,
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

  /// "Assisted by" (specs/015 T057): a second doctor who earns on this line.
  final String? assistantId;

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
    String? assistantId,
    bool clearAssistant = false,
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
    assistantId: clearAssistant ? null : (assistantId ?? this.assistantId),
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
    assistantId,
  ];
}

/// The doctor's follow-up decision at checkout (specs/visit-flow §3.3, mode `doctor_decides`): none,
/// free, a reduced fee (the follow-up service's price) or the full fee (the consultation's price).
enum FollowUpChoice { none, free, paid, full }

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
    this.approvalId,
    this.roundMinor = 100,
    this.rules = const ClinicRules(),
    this.diagnoses = const <DiagnosisOption>[],
    this.pickedDiagnoses = const <String>{},
    this.dxQuery = '',
    this.dxAll = false,
    this.notes = '',
    this.followUp = FollowUpChoice.none,
    this.followUpDays = 14,
    this.bookNext = false,
    this.saving = false,
    this.failure,
    this.result,
    this.money,
    this.billed = const <AlreadyBilled>[],
    this.billedOwedMinor = 0,
    this.oldDues = const <InvoiceEntity>[],
    this.addOldDues = false,
    this.freeFollowUp = false,
    this.advice,
    this.doctorName = '',
    this.dental,
  });

  /// New visit or follow-up, worked out again for the visit day (review A item 17): its line shows the
  /// last visit's date and when the follow-up ends; null until known (or no booking).
  final VisitAdvice? advice;
  final String doctorName;

  /// Where teeth make sense (specs/031 W-11); null while unknown or where nothing was given: the chart is offered.
  final DentalScope? dental;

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

  /// A manager's approval for a discount above [maxDiscountPct] on this bill (T043).
  final String? approvalId;
  final int roundMinor;
  final ClinicRules rules;
  final List<DiagnosisOption> diagnoses;
  final Set<String> pickedDiagnoses;

  /// The diagnosis search text.
  final String dxQuery;

  /// Show every diagnosis, not only the doctor's specialty.
  final bool dxAll;

  /// The doctor's own words (`visits.notes`).
  final String notes;
  final FollowUpChoice followUp;
  final int followUpDays;

  /// Open the book sheet for the next visit after saving.
  final bool bookNext;
  final bool saving;
  final Failure? failure;
  final RecordVisitResult? result;

  /// The patient's invoices and payments; null until loaded (or when the route gives none).
  final PatientMoney? money;

  /// Services already billed for this appointment (shown read-only, never billed again).
  final List<AlreadyBilled> billed;

  /// What is still owed on this appointment's bills (made at arrival, for example).
  final int billedOwedMinor;

  /// Open bills of earlier visits, the oldest first.
  final List<InvoiceEntity> oldDues;

  /// The old dues go on today's payment.
  final bool addOldDues;

  /// This visit is a free follow-up: nothing is billed for it.
  final bool freeFollowUp;

  int get oldDuesMinor => oldDues.fold<int>(0, (int a, InvoiceEntity i) => a + i.owedMinor);

  /// The old dues taken today.
  int get oldTakenMinor => addOldDues ? oldDuesMinor : 0;

  /// Today's visit: the new services plus what is still owed on its earlier bills.
  int get todayMinor => subtotalMinor + billedOwedMinor;

  /// Everything taken on this checkout before credit.
  int get totalDueMinor => todayMinor + oldTakenMinor;

  /// Something is owed or will be billed: the payment part of the sheet matters.
  bool get hasMoney => totalDueMinor > 0 || picked.isNotEmpty;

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

  /// The discount in percent of the gross, rounded up to 2 decimals (what an approval must cover).
  double get discountPct =>
      grossMinor <= 0 ? 0 : ((discountMinor * 10000 + grossMinor - 1) ~/ grossMinor) / 100;

  /// Above the limit and no approval yet.
  bool get needsApproval => overLimit && approvalId == null;

  bool get discountMissingReason =>
      picked.any((LineDraft l) => l.discount != null && (l.discountReasonCode ?? '').isEmpty) ||
      (invoiceDiscount != null && (invoiceDiscountReasonCode ?? '').isEmpty);

  bool get hasMissingPrice => picked.any((LineDraft l) => l.unitMinor == null);

  /// No diagnosis chip and no doctor's words.
  bool get diagnosisMissing => pickedDiagnoses.isEmpty && notes.trim().isEmpty;

  /// Credit that can be used on this visit.
  int get creditUsableMinor =>
      useCredit ? (balance.creditMinor < totalDueMinor ? balance.creditMinor : totalDueMinor) : 0;

  /// What is owed after credit: today's visit, the old dues when added, less the credit used.
  int get dueMinor => totalDueMinor - creditUsableMinor;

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
    String? approvalId,
    bool clearApproval = false,
    int? roundMinor,
    ClinicRules? rules,
    List<DiagnosisOption>? diagnoses,
    Set<String>? pickedDiagnoses,
    String? dxQuery,
    bool? dxAll,
    String? notes,
    FollowUpChoice? followUp,
    int? followUpDays,
    bool? bookNext,
    bool? saving,
    Failure? failure,
    bool clearFailure = false,
    RecordVisitResult? result,
    PatientMoney? money,
    List<AlreadyBilled>? billed,
    int? billedOwedMinor,
    List<InvoiceEntity>? oldDues,
    bool? addOldDues,
    bool? freeFollowUp,
    VisitAdvice? advice,
    String? doctorName,
    DentalScope? dental,
  }) => RecordVisitState(
    dental: dental ?? this.dental,
    advice: advice ?? this.advice,
    doctorName: doctorName ?? this.doctorName,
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
    approvalId: clearApproval ? null : (approvalId ?? this.approvalId),
    roundMinor: roundMinor ?? this.roundMinor,
    rules: rules ?? this.rules,
    diagnoses: diagnoses ?? this.diagnoses,
    pickedDiagnoses: pickedDiagnoses ?? this.pickedDiagnoses,
    dxQuery: dxQuery ?? this.dxQuery,
    dxAll: dxAll ?? this.dxAll,
    notes: notes ?? this.notes,
    followUp: followUp ?? this.followUp,
    followUpDays: followUpDays ?? this.followUpDays,
    bookNext: bookNext ?? this.bookNext,
    saving: saving ?? this.saving,
    failure: clearFailure ? null : (failure ?? this.failure),
    result: result ?? this.result,
    money: money ?? this.money,
    billed: billed ?? this.billed,
    billedOwedMinor: billedOwedMinor ?? this.billedOwedMinor,
    oldDues: oldDues ?? this.oldDues,
    addOldDues: addOldDues ?? this.addOldDues,
    freeFollowUp: freeFollowUp ?? this.freeFollowUp,
  );

  @override
  List<Object?> get props => <Object?>[
    dental,
    advice,
    doctorName,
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
    approvalId,
    roundMinor,
    rules,
    diagnoses,
    pickedDiagnoses,
    dxQuery,
    dxAll,
    notes,
    followUp,
    followUpDays,
    bookNext,
    saving,
    failure,
    result,
    money,
    billed,
    billedOwedMinor,
    oldDues,
    addOldDues,
    freeFollowUp,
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
    this.saveDiagnosis,
    this.approvals,
    this.watchDoctors,
    this.autoCharges,
    this.advise,
    this.today,
    this.loadPlanSteps,
    this.loadDental,
    WatchPatientMoneyUsecase? watchMoney,
  }) : _hasMoney = watchMoney != null,
       super(
         RecordVisitState(
           roundMinor: roundMinor,
           followUpDays: args.checkout?.policy.days ?? 14,
           addOldDues: args.oldDuesDefault,
           freeFollowUp: args.checkout?.isFreeFollowUp ?? false,
         ),
       ) {
    unawaited(_advise());
    final Future<DentalScope> Function()? dentalLoader = loadDental;
    if (dentalLoader != null) {
      unawaited(
        dentalLoader().then((DentalScope d) {
          if (!isClosed) {
            _emit(state.copyWith(dental: d));
          }
        }),
      );
    }
    final WatchDoctorsUsecase? doctors = watchDoctors;
    if (doctors != null) {
      _subs.add(
        doctors(params: const WatchDoctorsParams()).listen((Either<Failure, List<DoctorEntity>> r) {
          r.fold((_) {}, (List<DoctorEntity> l) {
            final DoctorEntity? d = l.where((DoctorEntity x) => x.id == args.doctorId).firstOrNull;
            if (d != null && d.displayName != state.doctorName) {
              _emit(state.copyWith(doctorName: d.displayName));
            }
          });
        }),
      );
    }
    unawaited(
      loadLimit(params: const NoParams()).then(
        (Either<Failure, int?> r) =>
            r.fold((_) {}, (int? v) => _emit(state.copyWith(maxDiscountPct: v))),
      ),
    );
    _subs
      ..add(
        watchDiagnoses(params: const NoParams()).listen((Either<Failure, List<DiagnosisOption>> r) {
          r.fold((_) {}, (List<DiagnosisOption> v) => _emit(state.copyWith(diagnoses: v)));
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
            _decideEntry();
          });
        }),
      )
      ..add(
        watchMethods(params: const NoParams())
            .listen((Either<Failure, List<PaymentMethodEntity>> r) {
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
          r.fold((_) {}, (PatientBalance b) {
            if (!seesPayments) {
              // Readiness D1: payments do not reach this PC for this role; a balance would be wrong.
              return;
            }
            // Money paid ahead is used for today unless the receptionist unticks it.
            final bool first = !_creditSeen && b.creditMinor > 0;
            _creditSeen = _creditSeen || b.creditMinor > 0;
            _emit(state.copyWith(balance: b, useCredit: first ? true : null));
          });
        }),
      );
    if (watchMoney != null) {
      _subs.add(
        watchMoney(params: args.contactId).listen((Either<Failure, PatientMoney> r) {
          r.fold((_) {}, _onMoney);
        }),
      );
    }
  }

  final bool _hasMoney;
  bool _creditSeen = false;

  /// The patient's bills: this appointment's (already billed) and the open ones of earlier visits.
  void _onMoney(PatientMoney m) {
    final String? appt = args.appointmentId;
    final List<AlreadyBilled> billed = <AlreadyBilled>[];
    int owed = 0;
    final List<InvoiceEntity> old = <InvoiceEntity>[];
    for (final InvoiceEntity i in m.invoices) {
      if (i.voided) {
        continue;
      }
      if (appt != null && i.appointmentId == appt) {
        owed += i.owedMinor;
        for (final InvoiceLineEntity l in i.lines) {
          if (l.itemId != null) {
            billed.add(AlreadyBilled(line: l, paid: i.owedMinor == 0));
          }
        }
      } else if (i.owedMinor > 0) {
        old.add(i);
      }
    }
    old.sort((InvoiceEntity a, InvoiceEntity b) => a.issuedAt.compareTo(b.issuedAt));
    if (!seesPayments) {
      // Readiness D1: without the payments every old bill would look unpaid.
      old.clear();
    }
    _emit(
      state.copyWith(
        money: m,
        billed: billed,
        billedOwedMinor: owed,
        oldDues: old,
        // Nothing old any more (paid elsewhere): nothing to add.
        addOldDues: old.isEmpty ? false : null,
      ),
    );
    _decideEntry();
  }

  final RecordVisitArgs args;
  final CurrentMember? member;

  /// Whether [line]'s price may be changed here: always when the service has no list price (a price must
  /// be typed), else only with `billing.price_edit` (review D item 21). No session (plain tests): yes.
  bool canChangePrice(LineDraft line) =>
      line.listMinor == null || member == null || member!.can(Permission.billingPriceEdit);
  final ResolveListPriceUsecase resolvePrice;
  final RecordVisitAndBillUsecase record;

  /// Adds a diagnosis typed at checkout (needs `catalog.manage`); null = the text goes to the notes.
  final SaveDiagnosisUsecase? saveDiagnosis;

  /// Turns an over-limit discount into a request (T043); null = no approvals here (blocked as before).
  final ApprovalAsker? approvals;

  /// The services charged automatically as a visit opens (phase 2 visit charge rules); null: none ticked.
  final ResolveAutoChargesUsecase? autoCharges;

  /// New visit or follow-up for the visit day (review A item 17); null: not shown.
  final AdviseVisitKindUsecase? advise;

  /// The clinic's today (trusted clock), for the advice.
  final DateTime Function()? today;

  /// The kind the visit was booked as (what the advice is compared with).
  AppointmentKind get bookedKind => (args.checkout?.isFollowUpVisit ?? false)
      ? AppointmentKind.followUp
      : AppointmentKind.newVisit;

  Future<void> _advise() async {
    final AdviseVisitKindUsecase? u = advise;
    final DateTime Function()? now = today;
    if (u == null || now == null || args.appointmentId == null) {
      return;
    }
    final Either<Failure, VisitAdvice> r = await u(
      params: (contactId: args.contactId, doctorId: args.doctorId, day: now()),
    );
    r.fold((_) {}, (VisitAdvice a) => _emit(state.copyWith(advice: a)));
  }

  /// The invoice's id, made up front so an approval can point at it before it is saved. A new one is
  /// made whenever the bill changes after an approval, so an old approval never covers a new bill.
  String get invoiceId => _invoiceId;
  String _invoiceId = const Uuid().v4();
  final List<StreamSubscription<dynamic>> _subs = <StreamSubscription<dynamic>>[];
  bool _entryDecided = false;

  void _emit(RecordVisitState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  /// Records the manager's approval for the current bill.
  void setApproval(String id) => _emit(state.copyWith(approvalId: id));

  /// The bill changed: an approval for the old bill is no longer needed.
  RecordVisitState _billChanged(RecordVisitState next) {
    final String? old = state.approvalId;
    if (old == null) {
      return next;
    }
    _invoiceId = const Uuid().v4();
    unawaited(approvals?.drop(old));
    return next.copyWith(clearApproval: true);
  }

  /// The services and the bills are both known (or the route gives no bills).
  bool get ready => state.servicesLoaded && (!_hasMoney || state.money != null);

  /// The visit's entry line, decided once (specs/005 R11, visit flow): what is already billed for the
  /// appointment is shown read-only; a free follow-up bills nothing; otherwise the entry service (the
  /// booked one, else the consultation or the follow-up service by the follow-up fee) is ticked with
  /// its price, so a visit with nothing extra is one click.
  void _decideEntry() {
    if (_entryDecided || !ready) {
      return;
    }
    _entryDecided = true;
    if (args.recorded.isNotEmpty) {
      // The doctor recorded the services: bill those (minus what was billed at arrival).
      unawaited(_tickRecorded());
      return;
    }
    if (state.billed.isNotEmpty || state.freeFollowUp) {
      return;
    }
    final ServiceEntity? s = entryService;
    if (s != null && !isPicked(s.id)) {
      unawaited(toggle(s));
    }
    unawaited(_tickAutoCharges(s?.id));
  }

  /// The service this visit opens with: the booked one, else (for a walk-in or a booking made without
  /// one) the doctor's consultation, or the follow-up service for a reduced-fee follow-up.
  ServiceEntity? get entryService {
    final String? booked = args.bookedItemId;
    if (booked != null) {
      for (final ServiceEntity s in state.offered) {
        if (s.id == booked) {
          return s;
        }
      }
      return null;
    }
    final CheckoutFollowUp? co = args.checkout;
    if (co == null || args.appointmentId == null || co.isFreeFollowUp) {
      return null;
    }
    // The same rule as booking and walk-in (EntryService).
    return EntryService.pick(
      offered: state.offered,
      departmentId: co.departmentId,
      followUp: co.isFollowUpVisit,
      fee: co.visitFee ?? FollowUpFee.paid,
    );
  }

  Future<void> _tickRecorded() async {
    final Set<String> billed = <String>{for (final AlreadyBilled b in state.billed) ?b.line.itemId};
    for (final RecordedService r in args.recorded) {
      final ServiceEntity? svc = state.offered
          .where((ServiceEntity x) => x.id == r.itemId)
          .firstOrNull;
      if (isClosed || svc == null || billed.contains(r.itemId) || isPicked(r.itemId)) {
        continue;
      }
      await toggle(svc);
      if (r.qty > 1) {
        setQty(r.itemId, r.qty);
      }
      if (r.site.isNotEmpty) {
        setSite(r.itemId, r.site);
      }
    }
  }

  /// Ticks the services the specialty's or doctor's rules charge with every visit (or the first one),
  /// besides the entry service [entryId]; each can still be unticked before saving.
  Future<void> _tickAutoCharges(String? entryId) async {
    final ResolveAutoChargesUsecase? u = autoCharges;
    if (u == null) {
      return;
    }
    final Either<Failure, List<String>> r = await u(
      params: AutoChargesParams(
        doctorId: args.doctorId,
        contactId: args.contactId,
        followUp: args.checkout?.isFollowUpVisit ?? false,
        entryItemId: entryId,
      ),
    );
    if (isClosed) {
      return;
    }
    for (final String id in r.getOrElse(() => const <String>[])) {
      final ServiceEntity? svc = state.offered.where((ServiceEntity x) => x.id == id).firstOrNull;
      final bool billed = state.billed.any((AlreadyBilled b) => b.line.itemId == id);
      if (svc != null && !billed && !isPicked(id)) {
        await toggle(svc);
      }
    }
  }

  /// Services already billed for this appointment are not offered again (they show on the bill).
  List<ServiceEntity> get filtered {
    final Set<String> billed = <String>{for (final AlreadyBilled b in state.billed) ?b.line.itemId};
    final String q = SearchNormalizer.normalize(state.query);
    return state.offered
        .where(
          (ServiceEntity s) =>
              !billed.contains(s.id) &&
              (q.isEmpty || SearchNormalizer.normalize(s.name).contains(q)),
        )
        .toList();
  }

  /// Ticks or unticks the old dues for today's payment.
  void setAddOldDues(bool on) => _emit(state.copyWith(addOldDues: on, clearAmount: true));

  void search(String text) => _emit(state.copyWith(query: text));

  bool isPicked(String serviceId) => state.picked.any((LineDraft l) => l.service.id == serviceId);

  /// The steps left on the person's accepted treatment plans (specs/031 F-07); null hides "From the plan".
  final Future<List<OpenPlanStep>> Function(String contactId)? loadPlanSteps;

  /// The doctor picks a step of the plan: its service is ticked and its teeth added to the line, so saving the
  /// visit ticks the step done. Answers false when the doctor does not offer that service.
  Future<bool> useStep(OpenPlanStep step) async {
    final String? itemId = step.itemId;
    final ServiceEntity? svc = itemId == null
        ? null
        : state.offered.where((ServiceEntity x) => x.id == itemId).firstOrNull;
    if (svc == null) {
      return false;
    }
    if (!isPicked(svc.id)) {
      await toggle(svc);
    }
    final Set<int> teeth = ToothNumbers.parse(step.site);
    if (teeth.isNotEmpty) {
      final LineDraft? line = state.picked
          .where((LineDraft l) => l.service.id == svc.id)
          .firstOrNull;
      final Set<int> all = <int>{...ToothNumbers.parse(line?.site), ...teeth};
      setSite(svc.id, ToothNumbers.format(all));
      if (all.length > (line?.qty ?? 1)) {
        setQty(svc.id, all.length);
      }
    }
    return true;
  }

  /// Ticks or unticks a service; a newly ticked one gets its list price.
  Future<void> toggle(ServiceEntity s) async {
    if (isPicked(s.id)) {
      _emit(
        _billChanged(
          state.copyWith(
            picked: state.picked.where((LineDraft l) => l.service.id != s.id).toList(),
            clearAmount: true,
          ),
        ),
      );
      return;
    }
    _emit(
      _billChanged(
        state.copyWith(
          picked: <LineDraft>[
            ...state.picked,
            LineDraft(service: s),
          ],
          clearAmount: true,
          clearFailure: true,
        ),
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
    final List<LineDraft> next = <LineDraft>[
      for (final LineDraft l in state.picked) l.service.id == serviceId ? change(l) : l,
    ];
    final RecordVisitState changed = state.copyWith(picked: next, clearAmount: true);
    // Only the price, quantity or discount change the bill; the site text does not.
    _emit(changed.bill == state.bill ? changed : _billChanged(changed));
  }

  void setQty(String serviceId, int qty) {
    final int q = qty.clamp(1, 99);
    _update(serviceId, (LineDraft l) => l.copyWith(qty: q));
  }

  /// The price charged for one; null clears it (a price must be typed).
  void setUnitPrice(String serviceId, int? minor) {
    _update(
      serviceId,
      (LineDraft l) => !canChangePrice(l)
          ? l
          : (minor == null ? l.copyWith(clearUnit: true) : l.copyWith(unitMinor: minor)),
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
      _billChanged(
        spec == null
            ? state.copyWith(clearInvoiceDiscount: true, clearAmount: true)
            : state.copyWith(
                invoiceDiscount: spec,
                invoiceDiscountReasonCode: reasonCode,
                invoiceDiscountReasonText: reasonText,
                clearAmount: true,
              ),
      ),
    );
  }

  void setSite(String serviceId, String text) =>
      _update(serviceId, (LineDraft l) => l.copyWith(site: text));

  /// The doctors an "Assisted by" can name (specs/015 T057); null hides the field.
  final WatchDoctorsUsecase? watchDoctors;

  /// Reads where teeth make sense (specs/031 W-11); null offers the chart on every service.
  final Future<DentalScope> Function()? loadDental;

  void setAssistant(String serviceId, String? doctorId) => _update(
    serviceId,
    (LineDraft l) => l.copyWith(assistantId: doctorId, clearAssistant: doctorId == null),
  );

  /// The diagnoses to show: the doctor's specialty first (all of them when searching or asked).
  List<DiagnosisOption> get shownDiagnoses {
    final String q = SearchNormalizer.normalize(state.dxQuery);
    final String? dep = args.checkout?.departmentId;
    final List<DiagnosisOption> all = state.diagnoses;
    if (q.isNotEmpty) {
      return all
          .where((DiagnosisOption d) => SearchNormalizer.normalize(d.name).contains(q))
          .toList();
    }
    final List<DiagnosisOption> mine = dep == null
        ? all
        : all.where((DiagnosisOption d) => d.departmentId == dep).toList();
    if (state.dxAll || mine.isEmpty) {
      return <DiagnosisOption>[...mine, ...all.where((DiagnosisOption d) => !mine.contains(d))];
    }
    return <DiagnosisOption>[
      ...mine,
      ...all.where(
        (DiagnosisOption d) => !mine.contains(d) && state.pickedDiagnoses.contains(d.id),
      ),
    ];
  }

  /// Some diagnoses of other specialties are hidden behind "All".
  bool get hasOtherDiagnoses {
    final String? dep = args.checkout?.departmentId;
    return dep != null &&
        state.diagnoses.any((DiagnosisOption d) => d.departmentId == dep) &&
        state.diagnoses.any((DiagnosisOption d) => d.departmentId != dep);
  }

  /// The typed search can be added as a new diagnosis (no exact match yet).
  bool get canAddTyped {
    final String q = SearchNormalizer.normalize(state.dxQuery);
    return q.length >= 2 &&
        !state.diagnoses.any((DiagnosisOption d) => SearchNormalizer.normalize(d.name) == q);
  }

  void searchDiagnoses(String text) => _emit(state.copyWith(dxQuery: text));

  void showAllDiagnoses(bool on) => _emit(state.copyWith(dxAll: on));

  void setNotes(String text) => _emit(state.copyWith(notes: text));

  /// Adds the typed text as a diagnosis and ticks it. Without `catalog.manage` the text is added to the
  /// doctor's words instead. Returns true when it became a diagnosis.
  Future<bool> addTypedDiagnosis() async {
    final String text = state.dxQuery.trim();
    if (text.length < 2) {
      return false;
    }
    final SaveDiagnosisUsecase? save = saveDiagnosis;
    final bool may = member?.can(Permission.catalogManage) ?? false;
    if (save == null || !may) {
      final String n = state.notes.trim();
      _emit(state.copyWith(notes: n.isEmpty ? text : '$n\n$text', dxQuery: ''));
      return false;
    }
    final bool arabic = RegExp('[\u0600-\u06FF]').hasMatch(text);
    final Either<Failure, String> r = await save(
      params: (
        member: member,
        params: SaveDiagnosisParams(
          nameAr: arabic ? text : '',
          nameEn: arabic ? '' : text,
          departmentId: args.checkout?.departmentId,
        ),
      ),
    );
    return r.fold(
      (Failure f) {
        _emit(state.copyWith(failure: f));
        return false;
      },
      (String id) {
        _emit(state.copyWith(pickedDiagnoses: <String>{...state.pickedDiagnoses, id}, dxQuery: ''));
        return true;
      },
    );
  }

  /// The follow-up decision; granting one also suggests booking it.
  void setFollowUp(FollowUpChoice c) =>
      _emit(state.copyWith(followUp: c, bookNext: c != FollowUpChoice.none || state.bookNext));

  void setFollowUpDays(int days) => _emit(state.copyWith(followUpDays: days.clamp(1, 365)));

  void setBookNext(bool on) => _emit(state.copyWith(bookNext: on));

  /// The doctor decides at checkout (otherwise the rule decides, or there is no follow-up).
  bool get asksFollowUp =>
      clinical &&
      (args.checkout?.asks ?? false) &&
      args.checkout!.policy.mode == FollowUpMode.doctorDecides;

  /// The role reads the clinic's payments (readiness D1: they reach only these roles' PCs), so the
  /// patient's balance and old dues can be shown. No session (plain tests): yes.
  bool get seesPayments =>
      member == null ||
      member!.can(Permission.billingCollect) ||
      member!.can(Permission.billingReview) ||
      member!.can(Permission.reportsView) ||
      member!.can(Permission.cashManage);

  /// The member may write the visit's clinical content (notes, diagnoses, follow-up): visits.record.
  /// With billing.issue only, the sheet records the services and the invoice (readiness D3).
  /// No session (plain tests): yes.
  bool get clinical => member == null || member!.can(Permission.visitsRecord);

  /// The member issues the invoice (billing.issue). Without it (a doctor or room assistant unless the
  /// owner grants it) the sheet records the visit and its services with no prices, discounts,
  /// invoice or payment; reception issues the invoice. No session (plain tests): yes.
  bool get issues => member == null || member!.can(Permission.billingIssue);

  /// This visit is a follow-up: it may be saved with no service.
  bool get isFollowUpVisit => args.checkout?.isFollowUpVisit ?? false;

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

  /// A visit with nothing extra saves as it is: the entry was billed already, or it is a free
  /// follow-up, or the visit is a follow-up.
  bool get canSave =>
      (state.picked.isNotEmpty ||
          state.billed.isNotEmpty ||
          state.freeFollowUp ||
          isFollowUpVisit) &&
      ready &&
      !(clinical &&
          state.rules.visit.diagnosis == DiagnosisRule.required &&
          state.diagnosisMissing) &&
      !(issues && state.hasMissingPrice) &&
      !state.saving &&
      state.servicesLoaded &&
      !(issues && state.needsApproval) &&
      !state.picked.any((LineDraft l) => l.site.trim().length > 40) &&
      !(issues && state.discountMissingReason);

  /// Saves the visit, the invoice and (when [collect]) the payment. Returns the result, or null when
  /// refused (the reason is in `state.failure`).
  Future<RecordVisitResult?> save({required bool collect}) async {
    if (!canSave) {
      return null;
    }
    final bool issue = issues;
    final int pay = collect && issue ? state.payMinor : 0;
    final int credit = collect && issue ? state.creditUsableMinor : 0;
    final bool keep = state.billed.isNotEmpty;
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
          invoiceId: invoiceId,
          approvalId: issue && state.overLimit ? state.approvalId : null,
          diagnosisItemIds: clinical ? state.pickedDiagnoses.toList() : const <String>[],
          notes: !clinical || state.notes.trim().isEmpty ? null : state.notes.trim(),
          clinical: clinical,
          issue: issue,
          allowNoServices: isFollowUpVisit || state.freeFollowUp,
          keepBilled: keep,
          followUpDays: asksFollowUp && state.followUp != FollowUpChoice.none
              ? state.followUpDays
              : null,
          followUpFee: !asksFollowUp
              ? null
              : switch (state.followUp) {
                  FollowUpChoice.none => null,
                  FollowUpChoice.free => FollowUpFee.free.value,
                  FollowUpChoice.paid => FollowUpFee.paid.value,
                  FollowUpChoice.full => FollowUpFee.full.value,
                },
          roundMinor: state.roundMinor,
          invoiceDiscount: issue ? state.invoiceDiscount : null,
          invoiceDiscountReasonCode: issue ? state.invoiceDiscountReasonCode : null,
          invoiceDiscountReasonText: issue ? state.invoiceDiscountReasonText : null,
          lines: <VisitLineParams>[
            // What is already billed goes again as it is, so it is matched and not billed twice.
            for (final AlreadyBilled b in state.billed)
              VisitLineParams(
                itemId: b.line.itemId!,
                description: b.line.description,
                qty: b.line.qty,
                unitPriceMinor: b.line.unitPriceMinor,
                listPriceMinor: b.line.listPriceMinor,
                site: b.line.site,
              ),
            for (final LineDraft l in state.picked)
              VisitLineParams(
                itemId: l.service.id,
                description: l.service.name,
                qty: l.qty,
                // Without billing.issue no invoice is made: the price is not used.
                unitPriceMinor: l.unitMinor ?? 0,
                listPriceMinor: l.listMinor,
                site: l.site.trim().isEmpty ? null : l.site.trim(),
                discount: issue ? l.discount : null,
                discountReasonCode: issue ? l.discountReasonCode : null,
                discountReasonText: issue ? l.discountReasonText : null,
                assistantId: l.assistantId,
              ),
          ],
          collect: collect && issue && takes
              ? CollectPart(
                  amountMinor: pay,
                  methodId: state.methodId!,
                  reference: state.reference,
                  useCreditMinor: credit,
                  includeOldDues: state.oldTakenMinor > 0,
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
