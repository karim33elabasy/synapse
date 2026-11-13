import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';

class BillingRepoImpl with RepoExecutor implements BillingRepo {
  const BillingRepoImpl({required this.datasource});

  final LocalBillingDatasource datasource;

  @override
  Stream<Either<Failure, List<PaymentMethodEntity>>> watchMethods() =>
      executeStream(datasource.watchMethods);

  @override
  Stream<Either<Failure, PatientBalance>> watchBalance(String contactId) =>
      executeStream(() => datasource.watchBalance(contactId));

  @override
  Stream<Either<Failure, PatientMoney>> watchMoney(String contactId) =>
      executeStream(() => datasource.watchMoney(contactId));

  @override
  Stream<Either<Failure, List<ReviewFlagEntity>>> watchReviewFlags() =>
      executeStream(datasource.watchReviewFlags);

  @override
  Future<Either<Failure, ListPrice>> listPrice(ListPriceParams params) => execute(
    () => datasource.listPrice(
      itemId: params.itemId,
      doctorId: params.doctorId,
      branchId: params.branchId,
    ),
  );

  @override
  Future<Either<Failure, int?>> maxDiscountPct() => execute(datasource.maxDiscountPct);

  @override
  Future<Either<Failure, RecordVisitResult>> recordVisit(RecordVisitParams params) =>
      execute(() => datasource.recordVisit(params));

  @override
  Future<Either<Failure, CollectResult>> collect(CollectParams params) => execute(() async {
    final ({String receiptNo, int paid}) r = await datasource.collect(params);
    return CollectResult(receiptNo: r.receiptNo, paidMinor: r.paid);
  });

  @override
  Future<Either<Failure, String>> deposit(DepositParams params) =>
      execute(() => datasource.deposit(params));

  @override
  Future<Either<Failure, Unit>> voidInvoice(VoidInvoiceParams params) => execute(() async {
    await datasource.voidInvoice(params);
    return unit;
  });

  @override
  Future<Either<Failure, String>> refund(RefundParams params) =>
      execute(() => datasource.refund(params));

  @override
  Future<Either<Failure, ReceiptEntity>> receipt(String receiptNo) =>
      execute(() => datasource.receipt(receiptNo));

  @override
  Future<Either<Failure, MoneySettings>> moneySettings() => execute(datasource.moneySettings);

  @override
  Future<Either<Failure, String>> currencyCode() => execute(datasource.currencyCode);

  @override
  Future<Either<Failure, String?>> bookedItemId(String appointmentId) =>
      execute(() => datasource.bookedItemId(appointmentId));
}
