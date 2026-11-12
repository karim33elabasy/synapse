import 'package:equatable/equatable.dart';

class BranchEntity extends Equatable {
  const BranchEntity({required this.id, required this.name, required this.code});

  final String id;
  final String name;
  final String code;

  @override
  List<Object?> get props => <Object?>[id, name, code];
}
