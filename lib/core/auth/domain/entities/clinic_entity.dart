import 'package:equatable/equatable.dart';

class ClinicEntity extends Equatable {
  const ClinicEntity({required this.id, required this.name, required this.idleLockMinutes});

  final String id;
  final String name;
  final int idleLockMinutes;

  static const int defaultIdleLockMinutes = 10;

  @override
  List<Object?> get props => <Object?>[id, name, idleLockMinutes];
}
