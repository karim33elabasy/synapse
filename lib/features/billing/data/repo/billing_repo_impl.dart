import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/repo_executor.dart';
import 'package:synapse/features/billing/data/billing_remote.dart';
import 'package:synapse/features/billing/data/datasources/local_billing_datasource.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/domain/repo/billing_repo.dart';
import 'package:synapse/features/visits/domain/entities/visit_entities.dart';

class BillingRepoImpl with RepoExecutor implements BillingRepo {
  const BillingRepoImpl({
    required this.datasource,
    required this.remote,
    required this.identity,
    this.logo,
  });

  final LocalBillingDatasource datasource;
  final BillingRemote remote;
  final CurrentIdentity identity;

  /// The clinic logo cached on this PC; receipts print it. Null in tests.
  final LogoCache? logo;

  @override
  Stream<Either<Failure, List<PaymentMethodEntity>>> watchMethods() =>
      executeStream(datasource.watchMethods);

  @override
  Stream<Either<Failure, List<DiagnosisOption>>> watchDiagnoses() =>
      executeStream(datasource.watchDiagnoses);

  @override
  Stream<Either<Failure, List<PatientDiagnosis>>> watchPatientDiagnoses(String contactId) =>
      executeStream(() => datasource.watchPatientDiagnoses(contactId));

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
  Future<Either<Failure, List<String>>> autoCharges(AutoChargesParams params) => execute(
    () => datasource.autoCharges(
      datasource.db.getAll,
      datasource.db.getOptional,
      doctorId: params.doctorId,
      contactId: params.contactId,
      followUp: params.followUp,
      entryItemId: params.entryItemId,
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
      execute(() async => (await datasource.receipt(receiptNo)).withLogo(await logo?.bytes()));

  @override
  Future<Either<Failure, VisitSlipEntity>> visitSlip(String appointmentId) =>
      execute(() => datasource.visitSlip(appointmentId));

  @override
  Future<Either<Failure, MoneySettings>> moneySettings() => execute(datasource.moneySettings);

  @override
  Future<Either<Failure, String>> currencyCode() => execute(datasource.currencyCode);

  @override
  Future<Either<Failure, String?>> bookedItemId(String appointmentId) =>
      execute(() => datasource.bookedItemId(appointmentId));

  @override
  Stream<Either<Failure, MoneySettings>> watchMoneySettings() =>
      executeStream(datasource.watchMoneySettings);

  @override
  Future<Either<Failure, String>> savePaymentMethod(SaveMethodParams params) =>
      execute(() => datasource.savePaymentMethod(params));

  @override
  Future<Either<Failure, Unit>> setMethodDestination(SetMethodDestinationParams params) =>
      execute(() async {
        await datasource.setMethodDestination(params);
        return unit;
      });

  @override
  Future<Either<Failure, Unit>> reorderPaymentMethods(List<String> orderedIds) => execute(() async {
    await datasource.reorderPaymentMethods(orderedIds);
    return unit;
  });

  @override
  Stream<Either<Failure, List<RoleMoney>>> watchRolesMoney() =>
      executeStream(datasource.watchRolesMoney);

  @override
  Future<Either<Failure, Unit>> saveRoleMoney(SaveRoleMoneyParams params) => execute(() async {
    await remote.setRoleMoney(
      memberId: identity.memberId,
      roleId: params.roleId,
      patch: params.patch,
    );
    return unit;
  });

  @override
  Future<Either<Failure, Unit>> decideReviewFlag(DecideFlagParams p) => execute(() async {
    if (p.accept) {
      await remote.decideReviewFlag(
        memberId: identity.memberId,
        flagId: p.flagId,
        decision: 'accepted',
        reason: p.reasonText,
      );
      return unit;
    }
    if (p.held) {
      // Readiness D2: a held row never reached the books; rejecting it keeps it out, with the reason.
      await remote.decideReviewFlag(
        memberId: identity.memberId,
        flagId: p.flagId,
        decision: 'rejected',
        reason: p.reasonText,
      );
      return unit;
    }
    final ({String entity, String id}) made = await datasource.reverseFlagged(
      p.entity,
      p.entityId,
      p.reasonText,
    );
    await remote.decideReviewFlag(
      memberId: identity.memberId,
      flagId: p.flagId,
      decision: 'reversed',
      reason: p.reasonText,
      reversingEntity: made.entity,
      reversingId: made.id,
    );
    return unit;
  });

  @override
  Future<Either<Failure, void>> recordBalanceReminder(
    String contactId,
    int owedMinor,
    String? appointmentId,
  ) => execute(() => datasource.recordBalanceReminder(contactId, owedMinor, appointmentId));

  @override
  Stream<Either<Failure, List<DiagnosisItem>>> watchAllDiagnoses() =>
      executeStream(datasource.watchAllDiagnoses);

  @override
  Future<Either<Failure, String>> saveDiagnosis(SaveDiagnosisParams params) =>
      execute(() => datasource.saveDiagnosis(params));

  @override
  Future<Either<Failure, String>> uploadLogo(Uint8List bytes, String ext) => execute(
    () => remote.uploadLogo(
      memberId: identity.memberId,
      orgId: identity.orgId,
      bytes: bytes,
      ext: ext,
    ),
  );
}
