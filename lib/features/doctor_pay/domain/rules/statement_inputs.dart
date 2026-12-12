import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';

/// A doctor's long-treatment dues still to come, worked out on the server (`doctor_case_dues`,
/// specs/032 §E): from unpaid instalments (on_collection), steps not done yet (on_step) and fixed
/// fees not earned yet (per step or per case).
class CaseDues extends Equatable {
  const CaseDues({this.toComeMinor = 0, this.stepsToComeMinor = 0, this.feesToComeMinor = 0});

  /// From the server's answer; zeros for anything missing.
  factory CaseDues.fromJson(Map<String, Object?> j) {
    int n(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}') ?? 0;
    return CaseDues(
      toComeMinor: n(j['to_come_minor']),
      stepsToComeMinor: n(j['steps_to_come_minor']),
      feesToComeMinor: n(j['fees_to_come_minor']),
    );
  }

  static const CaseDues none = CaseDues();

  final int toComeMinor;
  final int stepsToComeMinor;
  final int feesToComeMinor;

  @override
  List<Object?> get props => <Object?>[toComeMinor, stepsToComeMinor, feesToComeMinor];
}

/// Everything one statement needs. Rows may cover any dates (and other doctors): the builder keeps
/// this doctor's rows up to [toDay], and everything before [fromDay] goes into the opening balance.
class StatementInputs extends Equatable {
  const StatementInputs({
    required this.doctorId,
    required this.fromDay,
    required this.toDay,
    required this.plans,
    required this.earnings,
    required this.money,
    required this.shifts,
    this.rules = const <PayRule>[],
    this.owed = const <OwedLine>[],
    this.caseDues = CaseDues.none,
  });

  final String doctorId;
  final String fromDay;
  final String toDay;
  final List<PayPlan> plans;
  final List<PayRule> rules;
  final List<Earning> earnings;
  final List<DoctorMoney> money;
  final List<ShiftWorked> shifts;
  final List<OwedLine> owed;

  /// Long-treatment dues (not in [owed]: case invoices are left out of it).
  final CaseDues caseDues;

  @override
  List<Object?> get props => <Object?>[
    doctorId,
    fromDay,
    toDay,
    plans,
    rules,
    earnings,
    money,
    shifts,
    owed,
    caseDues,
  ];
}
