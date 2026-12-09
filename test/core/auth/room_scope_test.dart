import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

CurrentMember _m({String? doctor, String? assists}) => CurrentMember(
  memberId: 'm1',
  displayName: 'Member',
  roleKey: RoleKey.receptionist,
  permissions: const {},
  doctorId: doctor,
  assistsDoctorId: assists,
);

void main() {
  test('the room is the member\'s own doctor, else the doctor they assist, else none', () {
    expect(_m(doctor: 'd1').roomDoctorId, 'd1');
    expect(_m(assists: 'd2').roomDoctorId, 'd2');
    expect(_m(doctor: 'd1', assists: 'd2').roomDoctorId, 'd1');
    expect(_m().roomDoctorId, isNull);
  });

  test('several assistants of one doctor share that doctor\'s room', () {
    expect(_m(assists: 'd2').roomDoctorId, _m(assists: 'd2').roomDoctorId);
    expect(_m(assists: 'd2').roomDoctorId, isNot(_m(assists: 'd3').roomDoctorId));
  });
}
