import 'package:equatable/equatable.dart';

/// An active branch of the clinic, as a doctor can work in it.
class DoctorBranchEntity extends Equatable {
  const DoctorBranchEntity({required this.id, required this.name});

  final String id;
  final String name;

  @override
  List<Object?> get props => <Object?>[id, name];
}
