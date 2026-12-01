import 'package:equatable/equatable.dart';
import 'package:synapse/core/utils/money.dart';

/// What kind of visit a service is (research R5). Stored as its value.
enum ServiceType {
  consultation('consultation'),
  followUp('follow_up'),
  procedure('procedure'),
  session('session'),
  other('other');

  const ServiceType(this.value);

  final String value;

  static ServiceType fromValue(String? value) {
    for (final ServiceType t in ServiceType.values) {
      if (t.value == value) {
        return t;
      }
    }
    return ServiceType.other;
  }
}

/// A service the clinic sells, as shown in the catalog. The price is null until someone sets one.
class ServiceEntity extends Equatable {
  const ServiceEntity({
    required this.id,
    required this.departmentId,
    required this.serviceType,
    required this.name,
    required this.nameI18n,
    required this.durationMin,
    required this.isActive,
    this.slots,
    this.code,
    this.clinicPrice,
    this.presetKey,
    this.departmentName,
    this.departmentColorIndex = 0,
    this.costKind = 'none',
    this.costValue = 0,
    this.shownOnline = true,
  });

  /// A service for tests and gallery samples.
  factory ServiceEntity.fake({
    String id = 'svc-1',
    String name = 'Scaling',
    Money? price,
    String departmentId = 'dept-1',
  }) => ServiceEntity(
    id: id,
    departmentId: departmentId,
    serviceType: ServiceType.procedure,
    name: name,
    nameI18n: <String, String>{'en': name},
    durationMin: 45,
    isActive: true,
    clinicPrice: price,
  );

  final String id;
  final String departmentId;
  final ServiceType serviceType;
  final String name;
  final Map<String, String> nameI18n;
  final String? code;
  final int durationMin;

  /// How many of the doctor's slots in a row one booking of this service takes (1–4); null works it out
  /// from [durationMin] (see `SlotGrid.slotsOf`).
  final int? slots;

  /// Null means the service needs a price.
  final Money? clinicPrice;
  final bool isActive;
  final String? presetKey;

  /// Shown beside the service in the catalog (the specialty's name and hue).
  final String? departmentName;
  final int departmentColorIndex;

  /// The lab or material cost (specs/015 R5): `none`, `fixed` (minor units per unit) or
  /// `percent` (basis points of the price).
  final String costKind;
  final int costValue;

  /// Shown on the clinic's website (specs/024).
  final bool shownOnline;

  bool get needsPrice => clinicPrice == null;

  /// A price of zero: the service is given free of charge.
  bool get isFree => clinicPrice != null && clinicPrice!.isZero;

  String displayName(String languageCode) => nameI18n[languageCode] ?? name;

  @override
  List<Object?> get props => <Object?>[
    id,
    departmentId,
    serviceType,
    name,
    nameI18n,
    code,
    durationMin,
    slots,
    clinicPrice,
    isActive,
    presetKey,
    departmentName,
    departmentColorIndex,
    costKind,
    costValue,
    shownOnline,
  ];
}
