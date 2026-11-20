import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/domain/specs/activity_spec.dart';
import 'package:synapse/features/reports/domain/specs/cash_debt_specs.dart';
import 'package:synapse/features/reports/domain/specs/daily_summary.dart';
import 'package:synapse/features/reports/domain/specs/doctor_service_specs.dart';
import 'package:synapse/features/reports/domain/specs/income_specs.dart';
import 'package:synapse/features/reports/domain/specs/patient_specs.dart';

/// Every report of the Reports tab, in the order of the list (contracts/ui-contract.md "/reports").
abstract class ReportCatalogue {
  static const List<ReportSpec<Object?>> all = <ReportSpec<Object?>>[
    DailySummarySpec(),
    IncomeSpec(),
    ExpensesNetSpec(),
    DoctorsSpec(),
    ServicesSpec(),
    CashDaysSpec(),
    DebtsSpec(),
    PatientsSpec(),
    AppointmentsSpec(),
    ActivitySpec(),
  ];

  static ReportSpec<Object?>? byId(String id) {
    for (final ReportSpec<Object?> s in all) {
      if (s.id == id) {
        return s;
      }
    }
    return null;
  }

  static List<ReportSpec<Object?>> of(ReportSection section) => <ReportSpec<Object?>>[
    for (final ReportSpec<Object?> s in all)
      if (s.section == section) s,
  ];
}
