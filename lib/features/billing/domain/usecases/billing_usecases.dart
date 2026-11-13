import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/failures/billing_failures.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';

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
    return _needs(
      params.member,
      <Permission>[Permission.visitsRecord, if (p.collect != null) Permission.billingCollect],
      () async {
        if (p.lines.isEmpty) {
          return const Left<Failure, RecordVisitResult>(NoServiceFailure());
        }
        final Either<Failure, int?> limit = await repo.maxDiscountPct();
        return limit.fold(
          Left<Failure, RecordVisitResult>.new,
          (int? max) => repo.recordVisit(p.withLimit(max)),
        );
      },
    );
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
    const <Permission>[Permission.billingCollect],
    () => repo.deposit(params.params),
  );
}

class VoidInvoiceUsecase extends MainUsecase<Unit, Acting<VoidInvoiceParams>> {
  const VoidInvoiceUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, Unit>> call({required Acting<VoidInvoiceParams> params}) => _needs(
    params.member,
    const <Permission>[Permission.billingVoid],
    () => repo.voidInvoice(params.params),
  );
}

class RefundUsecase extends MainUsecase<String, Acting<RefundParams>> {
  const RefundUsecase({required this.repo});

  final BillingRepo repo;

  @override
  Future<Either<Failure, String>> call({required Acting<RefundParams> params}) => _needs(
    params.member,
    const <Permission>[Permission.billingRefund],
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
