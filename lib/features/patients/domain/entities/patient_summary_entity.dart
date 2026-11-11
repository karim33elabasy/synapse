import 'package:equatable/equatable.dart';

/// What lists and search results carry.
class PatientSummaryEntity extends Equatable {
  const PatientSummaryEntity({
    required this.id,
    required this.code,
    required this.fullName,
    required this.phone,
    required this.updatedAt,
    this.birthDate,
  });

  final String id;
  final String code;
  final String fullName;

  /// E.164.
  final String phone;
  final DateTime? birthDate;
  final DateTime updatedAt;

  static final PatientSummaryEntity fake = PatientSummaryEntity(
    id: '11111111-1111-4111-8111-111111111111',
    code: 'LOC-A-000001',
    fullName: 'أحمد مصطفى',
    phone: '+201012345678',
    updatedAt: DateTime.utc(2026, 11, 11, 9),
  );

  @override
  List<Object?> get props => <Object?>[
    id,
    code,
    fullName,
    phone,
    birthDate,
    updatedAt,
  ];
}
