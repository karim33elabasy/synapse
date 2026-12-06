import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/failures/billing_failures.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/visits/domain/entities/visit_entities.dart';

Future<Either<Failure, T>> _needs<T>(
  CurrentMember? member,
  List<Permission> all,
  Future<Either<Failure, T>> Function() run,
) {
  if (member == null || !all.every(member.can)) {
    return Future<Either<Failure, T>>.value(Left<Failure, T>(const NoPermissionFailure()));
  }
  return run();
}

class WatchPaymentMethodsUsecase extends StreamUsecase<List<PaymentMethodEntity>, NoParams> {
  const WatchPaymentMethodsUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, List<PaymentMethodEntity>>> call({required NoParams params}) =>
      repo.watchMethods();
}

class WatchPatientBalanceUsecase extends StreamUsecase<PatientBalance, String> {
  const WatchPatientBalanceUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, PatientBalance>> call({required String params}) =>
      repo.watchBalance(params);
}

class WatchPatientMoneyUsecase extends StreamUsecase<PatientMoney, String> {
  const WatchPatientMoneyUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, PatientMoney>> call({required String params}) => repo.watchMoney(params);
}

class WatchReviewFlagsUsecase extends StreamUsecase<List<ReviewFlagEntity>, NoParams> {
  const WatchReviewFlagsUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, List<ReviewFlagEntity>>> call({required NoParams params}) =>
      repo.watchReviewFlags();
}

/// What the price list says for a service; null price when none is set (the receptionist types one).
class ResolveListPriceUsecase extends MainUsecase<ListPrice, ListPriceParams> {
  const ResolveListPriceUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, ListPrice>> call({required ListPriceParams params}) =>
      repo.listPrice(params);
}

/// Records the visit, bills it and takes the payment, in one save (FR-001 to FR-019).
class RecordVisitAndBillUsecase extends MainUsecase<RecordVisitResult, Acting<RecordVisitParams>> {
  const RecordVisitAndBillUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, RecordVisitResult>> call({required Acting<RecordVisitParams> params}) {
    final RecordVisitParams p = params.params;
    final CurrentMember? m = params.member;
    // Readiness D3: only billing.issue issues invoices; clinical content (notes, diagnoses,
    // follow-up) needs visits.record. A doctor without billing.issue records the visit unbilled.
    if (m == null ||
        !(p.issue || p.clinical) ||
        (p.issue && !m.can(Permission.billingIssue)) ||
        (p.clinical && !m.can(Permission.visitsRecord)) ||
        (!p.issue && p.collect != null)) {
      return Future<Either<Failure, RecordVisitResult>>.value(
        const Left<Failure, RecordVisitResult>(NoPermissionFailure()),
      );
    }
    return _needs(m, <Permission>[if (p.collect != null) Permission.billingCollect], () async {
      if (p.lines.isEmpty && !p.allowNoServices) {
        return const Left<Failure, RecordVisitResult>(NoServiceFailure());
      }
      final Either<Failure, int?> limit = await repo.maxDiscountPct();
      return limit.fold(
        Left<Failure, RecordVisitResult>.new,
        (int? max) => repo.recordVisit(p.withLimit(max)),
      );
    });
  }
}

class CollectUsecase extends MainUsecase<CollectResult, Acting<CollectParams>> {
  const CollectUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, CollectResult>> call({required Acting<CollectParams> params}) => _needs(
    params.member,
    const <Permission>[Permission.billingCollect],
    () => repo.collect(params.params),
  );
}

class TakeDepositUsecase extends MainUsecase<String, Acting<DepositParams>> {
  const TakeDepositUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, String>> call({required Acting<DepositParams> params}) => _needs(
    params.member,
    // A manager's `collect` approval stands in for the permission; the server re-checks it.
    <Permission>[if (params.params.approvalId == null) Permission.billingCollect],
    () => repo.deposit(params.params),
  );
}

class VoidInvoiceUsecase extends MainUsecase<Unit, Acting<VoidInvoiceParams>> {
  const VoidInvoiceUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required Acting<VoidInvoiceParams> params}) => _needs(
    params.member,
    // A manager's approval stands in for the permission; the server re-checks it (T043).
    <Permission>[if (params.params.approvalId == null) Permission.billingVoid],
    () => repo.voidInvoice(params.params),
  );
}

class RefundUsecase extends MainUsecase<String, Acting<RefundParams>> {
  const RefundUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, String>> call({required Acting<RefundParams> params}) => _needs(
    params.member,
    <Permission>[if (params.params.approvalId == null) Permission.billingRefund],
    () => repo.refund(params.params),
  );
}

/// What a receipt prints, read from this PC by its number.
class BuildReceiptUsecase extends MainUsecase<ReceiptEntity, String> {
  const BuildReceiptUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, ReceiptEntity>> call({required String params}) => repo.receipt(params);
}

/// The clinic's money settings, read once when a money screen opens.
class LoadMoneySettingsUsecase extends MainUsecase<MoneySettings, NoParams> {
  const LoadMoneySettingsUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, MoneySettings>> call({required NoParams params}) => repo.moneySettings();
}

class LoadClinicCurrencyUsecase extends MainUsecase<String, NoParams> {
  const LoadClinicCurrencyUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, String>> call({required NoParams params}) => repo.currencyCode();
}

class LoadBookedItemUsecase extends MainUsecase<String?, String> {
  const LoadBookedItemUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, String?>> call({required String params}) => repo.bookedItemId(params);
}

class WatchMoneySettingsUsecase extends StreamUsecase<MoneySettings, NoParams> {
  const WatchMoneySettingsUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, MoneySettings>> call({required NoParams params}) =>
      repo.watchMoneySettings();
}

class WatchRolesMoneyUsecase extends StreamUsecase<List<RoleMoney>, NoParams> {
  const WatchRolesMoneyUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, List<RoleMoney>>> call({required NoParams params}) =>
      repo.watchRolesMoney();
}

/// Adds or changes a payment method (`settings.clinic`); the clinic keeps one active cash method.
class SavePaymentMethodUsecase extends MainUsecase<String, Acting<SaveMethodParams>> {
  const SavePaymentMethodUsecase({required this.repo});

  final BillingRepo repo;

  static Failure? validate(SaveMethodParams p) {
    for (final String n in <String>[p.nameAr.trim(), p.nameEn.trim()]) {
      if (n.length > 40) {
        return const ValidationFailure(field: 'name', messageKey: BillingStrings.errMethodName);
      }
    }
    if (p.id == null && p.nameAr.trim().isEmpty && p.nameEn.trim().isEmpty) {
      return const ValidationFailure(field: 'name', messageKey: BillingStrings.errMethodName);
    }
    return null;
  }

  @override
  Future<Either<Failure, String>> call({required Acting<SaveMethodParams> params}) {
    final Failure? bad = validate(params.params);
    if (bad != null) {
      return Future<Either<Failure, String>>.value(Left<Failure, String>(bad));
    }
    return _needs(params.member, const <Permission>[
      Permission.settingsClinic,
    ], () => repo.savePaymentMethod(params.params));
  }
}

class ReorderPaymentMethodsUsecase extends MainUsecase<Unit, Acting<List<String>>> {
  const ReorderPaymentMethodsUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required Acting<List<String>> params}) => _needs(
    params.member,
    const <Permission>[Permission.settingsClinic],
    () => repo.reorderPaymentMethods(params.params),
  );
}

/// The owner sets a role's money permissions and discount limit (online only).
class SaveRoleMoneyUsecase extends MainUsecase<Unit, Acting<SaveRoleMoneyParams>> {
  const SaveRoleMoneyUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required Acting<SaveRoleMoneyParams> params}) => _needs(
    params.member,
    const <Permission>[Permission.settingsClinic],
    () => repo.saveRoleMoney(params.params),
  );
}

/// The acting member's discount limit in percent; null = no limit.
class LoadDiscountLimitUsecase extends MainUsecase<int?, NoParams> {
  const LoadDiscountLimitUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, int?>> call({required NoParams params}) => repo.maxDiscountPct();
}

class WatchDiagnosesUsecase extends StreamUsecase<List<DiagnosisOption>, NoParams> {
  const WatchDiagnosesUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, List<DiagnosisOption>>> call({required NoParams params}) =>
      repo.watchDiagnoses();
}

/// The diagnoses recorded on a patient's visits, for the profile.
class WatchPatientDiagnosesUsecase extends StreamUsecase<List<PatientDiagnosis>, String> {
  const WatchPatientDiagnosesUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, List<PatientDiagnosis>>> call({required String params}) =>
      repo.watchPatientDiagnoses(params);
}

/// The owner accepts a "To review" entry, or reverses it with a reason.
class DecideReviewFlagUsecase extends MainUsecase<Unit, Acting<DecideFlagParams>> {
  const DecideReviewFlagUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required Acting<DecideFlagParams> params}) {
    final DecideFlagParams p = params.params;
    if (!p.accept && (p.reasonText ?? '').trim().isEmpty) {
      return Future<Either<Failure, Unit>>.value(
        const Left<Failure, Unit>(ReasonRequiredFailure()),
      );
    }
    return _needs(params.member, const <Permission>[
      Permission.billingReview,
    ], () => repo.decideReviewFlag(p));
  }
}

/// What the visit slip of an appointment prints.
class BuildVisitSlipUsecase extends MainUsecase<VisitSlipEntity, String> {
  const BuildVisitSlipUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, VisitSlipEntity>> call({required String params}) => repo.visitSlip(params);
}

/// One "balance reminded" history entry per arrival (slice 005 carry-over).
class RecordBalanceReminderUsecase
    extends MainUsecase<void, ({String contactId, int owedMinor, String? appointmentId})> {
  const RecordBalanceReminderUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, void>> call({
    required ({String contactId, int owedMinor, String? appointmentId}) params,
  }) => repo.recordBalanceReminder(params.contactId, params.owedMinor, params.appointmentId);
}

class WatchAllDiagnosesUsecase extends StreamUsecase<List<DiagnosisItem>, NoParams> {
  const WatchAllDiagnosesUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Stream<Either<Failure, List<DiagnosisItem>>> call({required NoParams params}) =>
      repo.watchAllDiagnoses();
}

class SaveDiagnosisUsecase extends MainUsecase<String, Acting<SaveDiagnosisParams>> {
  const SaveDiagnosisUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, String>> call({required Acting<SaveDiagnosisParams> params}) => _needs(
    params.member,
    const <Permission>[Permission.catalogManage],
    () => repo.saveDiagnosis(params.params),
  );
}

/// Uploads the clinic logo (the owner); returns its path in the clinic's storage.
class UploadLogoUsecase extends MainUsecase<String, Acting<({Uint8List bytes, String ext})>> {
  const UploadLogoUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, String>> call({required Acting<({Uint8List bytes, String ext})> params}) =>
      _needs(params.member, const <Permission>[
        Permission.settingsClinic,
      ], () => repo.uploadLogo(params.params.bytes, params.params.ext));
}

/// The services a visit is charged automatically (the specialty's and the doctor's visit charge rules):
/// Record visit ticks them as it opens, like arrival bills them (phase 2).
class ResolveAutoChargesUsecase extends MainUsecase<List<String>, AutoChargesParams> {
  const ResolveAutoChargesUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, List<String>>> call({required AutoChargesParams params}) =>
      repo.autoCharges(params);
}
