import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/presentation/widgets/doctor_follow_up_section.dart';

void main() {
  const DepartmentEntity internal = DepartmentEntity(
    id: 'dep',
    name: 'Internal',
    nameI18n: <String, String>{},
    colorIndex: 0,
    isActive: true,
    followUp: <String, dynamic>{'mode': 'auto', 'days': 10, 'fee': 'paid'},
  );

  test('a doctor who follows the specialty shows the specialty\'s real rule', () {
    final DoctorEntity d = DoctorEntity.fake(departmentId: 'dep');
    final ({FollowUpPolicy policy, FollowUpSource source}) f = followUpInForce(
      doctor: d,
      specialty: internal,
      clinic: const FollowUpPolicy(days: 14),
    );
    expect(f.source, FollowUpSource.specialty);
    expect(f.policy.days, 10);
    expect(f.policy.fee, FollowUpFee.paid);
  });

  test('no rule on the doctor or the specialty: the clinic\'s', () {
    final ({FollowUpPolicy policy, FollowUpSource source}) f = followUpInForce(
      doctor: DoctorEntity.fake(),
      clinic: const FollowUpPolicy(mode: FollowUpMode.none),
    );
    expect(f.source, FollowUpSource.clinic);
    expect(f.policy.mode, FollowUpMode.none);
  });
}
