import 'package:synapse/core/auth/domain/entities/branch_entity.dart';

class BranchModel extends BranchEntity {
  const BranchModel({required super.id, required super.name, required super.code});

  factory BranchModel.fromJson(Map<String, dynamic> json) => BranchModel(
    id: json['id'] as String,
    name: json['name'] as String,
    code: json['code'] as String,
  );
}
