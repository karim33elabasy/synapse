import 'package:equatable/equatable.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/earning.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_inputs.dart';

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
  ];
}
