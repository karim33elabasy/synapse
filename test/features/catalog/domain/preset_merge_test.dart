import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/rules/preset_merge.dart';

PresetSpecialty _spec() => const PresetSpecialty(
  key: 'dentistry',
  names: <String, String>{'ar': 'أسنان', 'en': 'Dentistry'},
  colorIndex: 0,
  reviewed: false,
  services: <PresetService>[
    PresetService(
      key: 'dentistry.scaling',
      names: <String, String>{'ar': 'تنظيف جير', 'en': 'Scaling'},
      serviceType: 'procedure',
      durationMin: 45,
    ),
    PresetService(
      key: 'dentistry.exam',
      names: <String, String>{'ar': 'كشف', 'en': 'Examination'},
      serviceType: 'consultation',
      durationMin: 20,
    ),
    PresetService(
      key: 'dentistry.filling',
      names: <String, String>{'ar': 'حشو', 'en': 'Filling'},
      serviceType: 'procedure',
      durationMin: 45,
    ),
  ],
);

ServiceEntity _svc(String name, {String? presetKey, Map<String, String>? i18n}) => ServiceEntity(
  id: name,
  departmentId: 'dept',
  serviceType: ServiceType.procedure,
  name: name,
  nameI18n: i18n ?? <String, String>{'en': name},
  durationMin: 30,
  isActive: true,
  presetKey: presetKey,
);

void main() {
  test('nothing in the clinic yet: every preset service is new', () {
    expect(
      PresetMerge.newServices(
        _spec(),
        const <ServiceEntity>[],
        null,
      ).map((PresetService s) => s.key),
      <String>['dentistry.scaling', 'dentistry.exam', 'dentistry.filling'],
    );
  });

  test('a service with the same preset key is skipped', () {
    final List<PresetService> left = PresetMerge.newServices(_spec(), <ServiceEntity>[
      _svc('Scaling and cleaning', presetKey: 'dentistry.scaling'),
    ], 'dept');
    expect(left.map((PresetService s) => s.key), isNot(contains('dentistry.scaling')));
  });

  test('a service with the same name is skipped, however the hamza was typed', () {
    final List<PresetService> left = PresetMerge.newServices(_spec(), <ServiceEntity>[
      _svc('كشف', i18n: <String, String>{'ar': 'كشف'}),
    ], 'dept');
    expect(left.map((PresetService s) => s.key), isNot(contains('dentistry.exam')));
    final List<PresetService> hamza = PresetMerge.newServices(
      const PresetSpecialty(
        key: 'k',
        names: <String, String>{'ar': 'أ', 'en': 'A'},
        colorIndex: 0,
        reviewed: false,
        services: <PresetService>[
          PresetService(
            key: 'k.a',
            names: <String, String>{'ar': 'أحمد'},
            serviceType: 'other',
            durationMin: 5,
          ),
        ],
      ),
      <ServiceEntity>[
        _svc('احمد', i18n: <String, String>{'ar': 'احمد'}),
      ],
      'dept',
    );
    expect(hamza, isEmpty, reason: 'أحمد and احمد are the same name');
  });

  test('a service of another language with the same name counts too', () {
    final List<PresetService> left = PresetMerge.newServices(_spec(), <ServiceEntity>[
      _svc('Filling', i18n: <String, String>{'en': 'Filling'}),
    ], 'dept');
    expect(left.map((PresetService s) => s.key), isNot(contains('dentistry.filling')));
  });

  test('the same name in another department does not block the preset service', () {
    final List<PresetService> left = PresetMerge.newServices(_spec(), <ServiceEntity>[
      _svc('Examination', i18n: <String, String>{'en': 'Examination'}),
    ], 'another-dept');
    expect(left.map((PresetService s) => s.key), contains('dentistry.exam'));
  });
}
