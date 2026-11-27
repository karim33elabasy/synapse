import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/visits/domain/entities/visit_entities.dart';

abstract class BillingRepo {
  Stream<Either<Failure, List<PaymentMethodEntity>>> watchMethods();

  Stream<Either<Failure, List<DiagnosisOption>>> watchDiagnoses();

  Stream<Either<Failure, List<PatientDiagnosis>>> watchPatientDiagnoses(String contactId);

  Stream<Either<Failure, PatientBalance>> watchBalance(String contactId);

  Stream<Either<Failure, PatientMoney>> watchMoney(String contactId);

  Stream<Either<Failure, List<ReviewFlagEntity>>> watchReviewFlags();

  Future<Either<Failure, ListPrice>> listPrice(ListPriceParams params);

  /// The services a visit is charged automatically besides [AutoChargesParams.entryItemId] (phase 2).
  Future<Either<Failure, List<String>>> autoCharges(AutoChargesParams params);

  /// The acting member's discount limit in percent; null = no limit.
  Future<Either<Failure, int?>> maxDiscountPct();

  Future<Either<Failure, RecordVisitResult>> recordVisit(RecordVisitParams params);

  Future<Either<Failure, CollectResult>> collect(CollectParams params);

  /// Returns the receipt number.
  Future<Either<Failure, String>> deposit(DepositParams params);

  Future<Either<Failure, Unit>> voidInvoice(VoidInvoiceParams params);

  /// Returns the receipt number.
  Future<Either<Failure, String>> refund(RefundParams params);

  Future<Either<Failure, VisitSlipEntity>> visitSlip(String appointmentId);

  Future<Either<Failure, MoneySettings>> moneySettings();

  Future<Either<Failure, String>> currencyCode();

  Future<Either<Failure, String?>> bookedItemId(String appointmentId);

  /// Everything the receipt of [receiptNo] prints, from this PC.
  Future<Either<Failure, ReceiptEntity>> receipt(String receiptNo);

  Stream<Either<Failure, MoneySettings>> watchMoneySettings();

  Future<Either<Failure, String>> savePaymentMethod(SaveMethodParams params);

  /// Points a non-cash method at the account its money goes to (a local row, synced).
  Future<Either<Failure, Unit>> setMethodDestination(SetMethodDestinationParams params);

  Future<Either<Failure, Unit>> reorderPaymentMethods(List<String> orderedIds);

  Stream<Either<Failure, List<RoleMoney>>> watchRolesMoney();

  /// Online only: `set_role_money`.
  Future<Either<Failure, Unit>> saveRoleMoney(SaveRoleMoneyParams params);

  /// Accepts or reverses a flagged money row (online: the server records the decision).
  Future<Either<Failure, Unit>> decideReviewFlag(DecideFlagParams params);
  Future<Either<Failure, void>> recordBalanceReminder(
    String contactId,
    int owedMinor,
    String? appointmentId,
  );
  Stream<Either<Failure, List<DiagnosisItem>>> watchAllDiagnoses();
  Future<Either<Failure, String>> saveDiagnosis(SaveDiagnosisParams params);
  Future<Either<Failure, String>> uploadLogo(Uint8List bytes, String ext);
}
