import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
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

  group('plan (specs/012 T036): diagnoses, re-tick and untick', () {
    const PresetCatalog preset = PresetCatalog(
      version: 2,
      specialties: <PresetSpecialty>[
        PresetSpecialty(
          key: 'dermatology',
          names: <String, String>{'ar': 'جلدية', 'en': 'Dermatology'},
          colorIndex: 1,
          reviewed: false,
          services: <PresetService>[
            PresetService(
              key: 'dermatology.examination',
              names: <String, String>{'ar': 'كشف', 'en': 'Examination'},
              serviceType: 'consultation',
              durationMin: 20,
            ),
            PresetService(
              key: 'dermatology.laser_hair',
              names: <String, String>{'ar': 'ليزر شعر', 'en': 'Laser hair removal'},
              serviceType: 'session',
              durationMin: 30,
            ),
          ],
          diagnoses: <PresetDiagnosis>[
            PresetDiagnosis(
              key: 'dermatology.acne_vulgaris',
              names: <String, String>{'ar': 'حب الشباب', 'en': 'Acne vulgaris'},
            ),
            PresetDiagnosis(
              key: 'dermatology.psoriasis',
              names: <String, String>{'ar': 'الصدفية', 'en': 'Psoriasis'},
            ),
          ],
        ),
        PresetSpecialty(
          key: 'other',
          names: <String, String>{'ar': 'تخصص آخر', 'en': 'Another specialty'},
          colorIndex: 3,
          reviewed: false,
          services: <PresetService>[],
          typedName: true,
        ),
      ],
    );

    ExistingItem item(
      String id,
      PresetItemKind kind, {
      String? key,
      String name = 'x',
      bool active = true,
      int uses = 0,
      String dept = 'derm',
    }) => ExistingItem(
      id: id,
      kind: kind,
      departmentId: dept,
      name: name,
      nameI18n: <String, String>{'en': name},
      presetKey: key,
      isActive: active,
      uses: uses,
    );

    const ExistingDepartment derm = ExistingDepartment(
      id: 'derm',
      name: 'جلدية',
      presetKey: 'dermatology',
      isActive: true,
    );

    test('ticking on an empty clinic adds the department, its services and its diagnoses', () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        const PresetExisting(),
        selection: const PresetSelection(tick: <String>{'dermatology'}),
      );
      expect(plan.departmentsToAdd.map((PresetSpecialty s) => s.key), <String>['dermatology']);
      expect(plan.servicesToAdd.map((PlannedItem<PresetService> p) => p.item.key), <String>[
        'dermatology.examination',
        'dermatology.laser_hair',
      ]);
      expect(plan.diagnosesToAdd.map((PlannedItem<PresetDiagnosis> p) => p.item.key), <String>[
        'dermatology.acne_vulgaris',
        'dermatology.psoriasis',
      ]);
      expect(
        plan.diagnosesToAdd.map((PlannedItem<PresetDiagnosis> p) => p.specialtyKey).toSet(),
        <String>{'dermatology'},
      );
    });

    test('ticking again adds nothing: no duplicates by preset key or by name', () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        PresetExisting(
          departments: const <ExistingDepartment>[derm],
          items: <ExistingItem>[
            item('s1', PresetItemKind.service, key: 'dermatology.examination'),
            item('s2', PresetItemKind.service, key: 'dermatology.laser_hair'),
            item('d1', PresetItemKind.diagnosis, key: 'dermatology.acne_vulgaris'),
            // Typed by hand with the same name: it counts as the preset one.
            item('d2', PresetItemKind.diagnosis, name: 'Psoriasis'),
          ],
        ),
        selection: const PresetSelection(tick: <String>{'dermatology'}),
      );
      expect(plan.isEmpty, isTrue);
    });

    test('a service and a diagnosis with the same name do not block each other', () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        PresetExisting(
          departments: const <ExistingDepartment>[derm],
          items: <ExistingItem>[item('s9', PresetItemKind.service, name: 'Psoriasis')],
        ),
        selection: const PresetSelection(tick: <String>{'dermatology'}),
      );
      expect(
        plan.diagnosesToAdd.map((PlannedItem<PresetDiagnosis> p) => p.item.key),
        contains('dermatology.psoriasis'),
      );
    });

    test('re-ticking after an untick turns the department and its preset items on again', () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        PresetExisting(
          departments: const <ExistingDepartment>[
            ExistingDepartment(
              id: 'derm',
              name: 'جلدية',
              presetKey: 'dermatology',
              isActive: false,
            ),
          ],
          items: <ExistingItem>[
            item('s1', PresetItemKind.service, key: 'dermatology.examination', active: false),
            item('s2', PresetItemKind.service, key: 'dermatology.laser_hair', active: false),
            item('d1', PresetItemKind.diagnosis, key: 'dermatology.acne_vulgaris', active: false),
            item('d2', PresetItemKind.diagnosis, key: 'dermatology.psoriasis', active: false),
          ],
        ),
        selection: const PresetSelection(tick: <String>{'dermatology'}),
      );
      expect(plan.departmentsToAdd, isEmpty);
      expect(plan.departmentsToTurnOn, <String>['derm']);
      expect(plan.servicesToAdd, isEmpty);
      expect(plan.diagnosesToAdd, isEmpty);
      expect(plan.toTurnOn.map((ExistingItem i) => i.id), <String>['s1', 's2', 'd1', 'd2']);
    });

    test("a hand-made department with the same name is the specialty's department", () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        const PresetExisting(
          departments: <ExistingDepartment>[
            ExistingDepartment(id: 'mine', name: 'Dermatology', isActive: true),
          ],
        ),
        selection: const PresetSelection(tick: <String>{'dermatology'}),
      );
      expect(plan.departmentsToAdd, isEmpty);
      expect(plan.diagnosesToAdd, hasLength(2));
    });

    test('"Other" brings nothing by itself: the owner types its name', () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        const PresetExisting(),
        selection: const PresetSelection(tick: <String>{'other'}),
      );
      expect(plan.isEmpty, isTrue);
    });

    test('untick: unused items are turned off, used ones are kept with their counts', () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        PresetExisting(
          departments: const <ExistingDepartment>[derm],
          items: <ExistingItem>[
            item('s1', PresetItemKind.service, key: 'dermatology.examination', uses: 12),
            item('s2', PresetItemKind.service, key: 'dermatology.laser_hair', uses: 4),
            item('d1', PresetItemKind.diagnosis, key: 'dermatology.acne_vulgaris'),
            item('d2', PresetItemKind.diagnosis, key: 'dermatology.psoriasis', active: false),
            item('o1', PresetItemKind.service, dept: 'another-dept'),
          ],
        ),
        selection: const PresetSelection(untick: <String>{'derm'}),
      );
      expect(plan.toTurnOff.map((ExistingItem i) => i.id), <String>['d1']);
      expect(plan.usedKept.map((ExistingItem i) => i.id), <String>['s1', 's2']);
      expect(plan.usedKept.map((ExistingItem i) => i.uses), <int>[12, 4]);
      expect(plan.departmentsToTurnOff, <String>['derm']);
      expect(plan.departmentsKept, isEmpty);
      expect(plan.servicesToAdd, isEmpty);
    });

    test('untick: the department stays on while a doctor works in it', () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        PresetExisting(
          departments: const <ExistingDepartment>[
            ExistingDepartment(
              id: 'derm',
              name: 'جلدية',
              presetKey: 'dermatology',
              isActive: true,
              activeDoctors: 2,
            ),
          ],
          items: <ExistingItem>[item('d1', PresetItemKind.diagnosis, key: 'dermatology.psoriasis')],
        ),
        selection: const PresetSelection(untick: <String>{'derm'}),
      );
      expect(plan.toTurnOff.map((ExistingItem i) => i.id), <String>['d1']);
      expect(plan.departmentsToTurnOff, isEmpty);
      expect(plan.departmentsKept.single.activeDoctors, 2);
    });

    test('unticking twice changes nothing the second time', () {
      final PresetPlan plan = PresetMerge.plan(
        preset,
        PresetExisting(
          departments: const <ExistingDepartment>[
            ExistingDepartment(
              id: 'derm',
              name: 'جلدية',
              presetKey: 'dermatology',
              isActive: false,
            ),
          ],
          items: <ExistingItem>[
            item(
              's1',
              PresetItemKind.service,
              key: 'dermatology.examination',
              active: false,
              uses: 3,
            ),
          ],
        ),
        selection: const PresetSelection(untick: <String>{'derm'}),
      );
      expect(plan.isEmpty, isTrue);
    });

    test('a version 1 preset parses with no diagnoses; version 2 has diagnoses and "Other"', () {
      final PresetCatalog v1 = PresetCatalog.fromJson(const <String, dynamic>{
        'version': 1,
        'specialties': <Map<String, dynamic>>[
          <String, dynamic>{
            'key': 'ent',
            'names': <String, String>{'en': 'ENT'},
            'services': <dynamic>[],
          },
        ],
      });
      expect(v1.specialties.single.diagnoses, isEmpty);
      expect(v1.specialties.single.typedName, isFalse);
      final PresetCatalog v2 = PresetCatalog.fromJson(const <String, dynamic>{
        'version': 2,
        'specialties': <Map<String, dynamic>>[
          <String, dynamic>{
            'key': 'ent',
            'names': <String, String>{'en': 'ENT'},
            'services': <dynamic>[],
            'diagnoses': <Map<String, dynamic>>[
              <String, dynamic>{
                'key': 'ent.tinnitus',
                'names': <String, String>{'ar': 'طنين الأذن', 'en': 'Tinnitus'},
              },
            ],
          },
          <String, dynamic>{
            'key': 'other',
            'names': <String, String>{'en': 'Other'},
            'typed_name': true,
          },
        ],
      });
      expect(v2.specialties.first.diagnoses.single.name('ar'), 'طنين الأذن');
      expect(v2.specialty('other')!.typedName, isTrue);
    });
  });
}
