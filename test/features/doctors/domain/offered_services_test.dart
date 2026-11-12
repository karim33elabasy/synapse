import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_service_rule_entity.dart';
import 'package:synapse/features/doctors/domain/rules/offered_services.dart';

ServiceEntity _svc(String id, String dept, {String? name, bool active = true}) {
  final ServiceEntity base = ServiceEntity.fake(id: id, departmentId: dept, name: name ?? id);
  return active
      ? base
      : ServiceEntity(
          id: base.id,
          departmentId: base.departmentId,
          serviceType: base.serviceType,
          name: base.name,
          nameI18n: base.nameI18n,
          durationMin: base.durationMin,
          isActive: false,
          clinicPrice: base.clinicPrice,
        );
}

void main() {
  final List<ServiceEntity> services = <ServiceEntity>[
    _svc('d.cleaning', 'dent', name: 'Cleaning'),
    _svc('d.xray', 'dent', name: 'X-ray'),
    _svc('d.old', 'dent', name: 'Old filling', active: false),
    _svc('d.filling', 'dent', name: 'Filling'),
    _svc('p.checkup', 'peds', name: 'Checkup'),
  ];
  final DoctorEntity all = DoctorEntity.fake(id: 'doc', departmentId: 'dent');
  final DoctorEntity none = const DoctorEntity(
    id: 'doc',
    name: 'Omar',
    departmentId: 'dent',
    offersAllOfSpecialty: false,
    isActive: true,
  );

  List<String> ids(List<ServiceEntity> l) => l.map((ServiceEntity s) => s.id).toList();

  DoctorServiceRuleEntity rule(OfferRule r, String item, {String doctor = 'doc'}) =>
      DoctorServiceRuleEntity(doctorId: doctor, itemId: item, rule: r);

  test('all of the specialty: active services of that specialty, sorted by name', () {
    final List<ServiceEntity> out = OfferedServices.resolve(
      doctor: all,
      allServices: services,
      rules: const <DoctorServiceRuleEntity>[],
    );
    expect(ids(out), <String>['d.cleaning', 'd.filling', 'd.xray']);
  });

  test('an inactive service is never offered, even when included', () {
    final List<ServiceEntity> out = OfferedServices.resolve(
      doctor: none,
      allServices: services,
      rules: <DoctorServiceRuleEntity>[rule(OfferRule.include, 'd.old')],
    );
    expect(ids(out), isEmpty);
  });

  test('an exclude removes a service of the specialty', () {
    final List<ServiceEntity> out = OfferedServices.resolve(
      doctor: all,
      allServices: services,
      rules: <DoctorServiceRuleEntity>[rule(OfferRule.exclude, 'd.xray')],
    );
    expect(ids(out), <String>['d.cleaning', 'd.filling']);
  });

  test(
    'an include adds a service from another specialty when the doctor offers none of their own',
    () {
      final List<ServiceEntity> out = OfferedServices.resolve(
        doctor: none,
        allServices: services,
        rules: <DoctorServiceRuleEntity>[rule(OfferRule.include, 'p.checkup')],
      );
      expect(ids(out), <String>['p.checkup']);
    },
  );

  test('rules of another doctor are ignored', () {
    final List<ServiceEntity> out = OfferedServices.resolve(
      doctor: all,
      allServices: services,
      rules: <DoctorServiceRuleEntity>[rule(OfferRule.exclude, 'd.xray', doctor: 'other')],
    );
    expect(ids(out), <String>['d.cleaning', 'd.filling', 'd.xray']);
  });

  test('an include wins over an exclude of the same service', () {
    final List<ServiceEntity> out = OfferedServices.resolve(
      doctor: all,
      allServices: services,
      rules: <DoctorServiceRuleEntity>[
        rule(OfferRule.exclude, 'd.xray'),
        rule(OfferRule.include, 'd.xray'),
      ],
    );
    expect(ids(out), contains('d.xray'));
  });
}
