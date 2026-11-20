import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/reports/domain/report_facts.dart';

export 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart' show PayLedger;
export 'package:synapse/features/reports/domain/report_facts.dart';

/// What the reports read (specs/015 R8): plain rows from the synced local tables. The data layer
/// answers with SQL; tests answer with lists. Every period is `fromDay..toDay`, both included.
abstract class ReportSource {
  /// Names of branches, doctors, methods, services, categories and members.
  Future<ReportNames> names();

  /// The money rows of the period and the lines of the invoices they pay.
  Future<IncomeData> income(String fromDay, String toDay, {String? branchId});

  Future<List<ExpenseFact>> expenses(String fromDay, String toDay, {String? branchId});

  /// Every doctor's pay rows up to [toDay]: all of them by default (a statement's opening balance
  /// needs the rows before the period), or from [fromDay] when only what was earned in a period is
  /// needed (from the first of its month, so a monthly guarantee still sees the whole month).
  Future<PayLedger> payLedger(String toDay, {String? fromDay});

  Future<List<CashDayFact>> cashDays(String fromDay, String toDay, {String? branchId});

  /// What patients owe on invoices issued up to [asOfDay] and not voided.
  Future<List<DebtFact>> debts(String asOfDay, {String? branchId, String? doctorId});

  Future<List<VisitFact>> visits(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  });

  Future<List<ApptFact>> appointments(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  });

  Future<List<ServiceLineFact>> serviceLines(
    String fromDay,
    String toDay, {
    String? branchId,
    String? doctorId,
  });

  /// The newest [limit] activity rows of the period.
  Future<AuditPage> audit(
    String fromDay,
    String toDay, {
    String? memberId,
    String? action,
    int limit = 2000,
  });
}
