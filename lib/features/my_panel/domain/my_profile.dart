import 'package:equatable/equatable.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

/// What "My panel" shows about the member working now. Read from this PC: the synced staff list
/// when it has arrived, otherwise what was saved at sign-in.
class MyProfile extends Equatable {
  const MyProfile({
    required this.memberId,
    required this.displayName,
    required this.signInName,
    required this.roleKey,
    this.roleName,
    this.gender,
  });

  final String memberId;
  final String displayName;
  final String signInName;
  final RoleKey roleKey;

  /// The name of a role the clinic made; null for the two fixed roles (their names are translated).
  final String? roleName;
  final MemberGender? gender;

  @override
  List<Object?> get props => <Object?>[
    memberId,
    displayName,
    signInName,
    roleKey,
    roleName,
    gender,
  ];
}

/// "Address me as": the member sets their own gender.
class SetMyGenderParams extends Equatable {
  const SetMyGenderParams({required this.memberId, required this.gender});

  final String memberId;
  final MemberGender gender;

  @override
  List<Object?> get props => <Object?>[memberId, gender];
}
