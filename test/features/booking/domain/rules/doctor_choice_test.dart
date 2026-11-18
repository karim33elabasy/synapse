import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

DoctorEntity _doctor(String id, String name, String dep) =>
    DoctorEntity(id: id, name: name, departmentId: dep, offersAllOfSpecialty: true, isActive: true);

DepartmentEntity _dep(String id) => DepartmentEntity(
  id: id,
  name: id,
  nameI18n: const <String, String>{},
  colorIndex: 0,
  isActive: true,
);

final DateTime _today = DateTime(2026, 11, 16);
final DateTime _tomorrow = DateTime(2026, 11, 17);

final DoctorEntity _hala = _doctor('d1', 'Hala', 'den');
final DoctorEntity _omar = _doctor('d2', 'Omar', 'den');
final DoctorEntity _sara = _doctor('d3', 'Sara', 'skin');

/// Hala: today from 19:00. Omar: today from 18:30. Sara: off today, tomorrow from 10:00.
final Map<String, List<DayChoice>> _days = <String, List<DayChoice>>{
  'd1': <DayChoice>[
    DayChoice(day: _today, works: true, free: 2, firstFreeMin: 1140),
    DayChoice(day: _tomorrow, works: true, free: 9, firstFreeMin: 600),
  ],
  'd2': <DayChoice>[
    DayChoice(day: _today, works: true, free: 4, firstFreeMin: 1110),
    DayChoice(day: _tomorrow, works: false, free: 0),
  ],
  'd3': <DayChoice>[
    DayChoice(day: _today, works: false, free: 0),
    DayChoice(day: _tomorrow, works: true, free: 6, firstFreeMin: 600),
  ],
};

DoctorPicker _picker({
  String? departmentId,
  bool todayOnly = false,
  String query = '',
  BookBy bookBy = BookBy.both,
  Map<String, List<DayChoice>>? days,
  Map<String, int>? waiting,
  DateTime? wanted,
  bool walkIn = false,
  List<DoctorEntity>? doctors,
}) => DoctorPicker(
  doctors: doctors ?? <DoctorEntity>[_hala, _omar, _sara],
  today: _today,
  departments: <DepartmentEntity>[_dep('den'), _dep('skin'), _dep('empty')],
  bookBy: bookBy,
  departmentId: departmentId,
  todayOnly: todayOnly,
  query: query,
  days: days ?? _days,
  waiting: waiting,
  wanted: wanted,
  walkIn: walkIn,
);

List<String> _ids(DoctorPicker p) => <String>[for (final DoctorOption o in p.rows) o.doctor.id];

void main() {
  group('specialties', () {
    test('only specialties with a doctor at the branch are offered', () {
      expect(_picker().specialties.map((DepartmentEntity d) => d.id), <String>['den', 'skin']);
      expect(_picker().showsSpecialties, isTrue);
    });

    test('one specialty: it is in effect and the chips are hidden', () {
      final DoctorPicker p = _picker(doctors: <DoctorEntity>[_hala, _omar]);
      expect(p.showsSpecialties, isFalse);
      expect(p.specialtyId, 'den');
      expect(p.firstAvailable?.doctor.id, 'd2');
    });

    test('the clinic books by doctor: no chips, no specialty, the app picks nobody', () {
      final DoctorPicker p = _picker(bookBy: BookBy.doctor, departmentId: 'den');
      expect(p.showsSpecialties, isFalse);
      expect(p.specialtyId, isNull);
      expect(_ids(p), hasLength(3));
      expect(p.firstAvailable, isNull);
    });

    test('specialty first: no rows until a specialty, a shortcut or a name is given', () {
      expect(_picker(bookBy: BookBy.specialty).waitsForSpecialty, isTrue);
      expect(_picker(bookBy: BookBy.specialty).rows, isEmpty);
      expect(_ids(_picker(bookBy: BookBy.specialty, departmentId: 'skin')), <String>['d3']);
      expect(_ids(_picker(bookBy: BookBy.specialty, todayOnly: true)), <String>['d2', 'd1']);
      expect(_ids(_picker(bookBy: BookBy.specialty, query: 'sar')), <String>['d3']);
    });
  });

  group('first available (booking)', () {
    test('the doctor of the specialty with the soonest free time', () {
      final DoctorPicker p = _picker(departmentId: 'den');
      expect(_ids(p), <String>['d2', 'd1']);
      expect(p.firstAvailable?.doctor.id, 'd2');
      expect(p.firstAvailable?.freeMin, 1110);
    });

    test('booking for tomorrow looks from tomorrow on', () {
      final DoctorPicker p = _picker(departmentId: 'den', wanted: _tomorrow);
      // Omar is off tomorrow and has nothing after it in the days we know.
      expect(_ids(p), <String>['d1', 'd2']);
      expect(p.firstAvailable?.doctor.id, 'd1');
      expect(p.firstAvailable?.freeDay, _tomorrow);
    });

    test('a doctor off today is offered on the first day with a free time', () {
      final DoctorOption? o = _picker(departmentId: 'skin').firstAvailable;
      expect(o?.doctor.id, 'd3');
      expect(o?.worksToday, isFalse);
      expect(o?.nextWorkDay, _tomorrow);
      expect(o?.freeDay, _tomorrow);
    });

    test('nobody is picked while a row is still loading, or with no specialty', () {
      final Map<String, List<DayChoice>> some = <String, List<DayChoice>>{'d1': _days['d1']!};
      expect(_picker(departmentId: 'den', days: some).settled, isFalse);
      expect(_picker(departmentId: 'den', days: some).firstAvailable, isNull);
      expect(_picker().firstAvailable, isNull);
    });

    test('nobody is picked when no doctor has a free time', () {
      final Map<String, List<DayChoice>> full = <String, List<DayChoice>>{
        'd3': <DayChoice>[DayChoice(day: _today, works: true, free: 0)],
      };
      expect(_picker(departmentId: 'skin', days: full).firstAvailable, isNull);
    });

    test('the same free time: the shorter queue first', () {
      final Map<String, List<DayChoice>> same = <String, List<DayChoice>>{
        'd1': <DayChoice>[DayChoice(day: _today, works: true, free: 1, firstFreeMin: 1110)],
        'd2': <DayChoice>[DayChoice(day: _today, works: true, free: 1, firstFreeMin: 1110)],
      };
      final DoctorPicker p = _picker(
        departmentId: 'den',
        days: same,
        waiting: const <String, int>{'d1': 1, 'd2': 4},
      );
      expect(p.firstAvailable?.doctor.id, 'd1');
    });
  });

  group("today's doctors and search", () {
    test("today's doctors lists every specialty, working today only", () {
      final DoctorPicker p = _picker(todayOnly: true, departmentId: 'skin');
      expect(_ids(p), <String>['d2', 'd1']);
      // Two doctors of the same shortcut and no specialty: reception chooses.
      expect(p.firstAvailable, isNull);
    });

    test('a name searches every doctor of the branch, whatever the specialty', () {
      expect(_ids(_picker(departmentId: 'den', query: 'SARA')), <String>['d3']);
      expect(_picker(departmentId: 'den', query: 'zz').rows, isEmpty);
      expect(_picker(departmentId: 'den', query: 'om').firstAvailable, isNull);
    });
  });

  group('walk-in', () {
    test('on shift today first, then the shortest queue; off today last', () {
      final DoctorPicker p = _picker(walkIn: true, waiting: const <String, int>{'d1': 1, 'd2': 5});
      expect(_ids(p), <String>['d1', 'd2', 'd3']);
    });

    test('the specialty picks the doctor on shift with the fewest waiting', () {
      final DoctorPicker p = _picker(
        walkIn: true,
        departmentId: 'den',
        waiting: const <String, int>{'d1': 1, 'd2': 5},
      );
      expect(p.firstAvailable?.doctor.id, 'd1');
      expect(p.firstAvailable?.waiting, 1);
    });

    test('the same queue: the soonest free time', () {
      final DoctorPicker p = _picker(
        walkIn: true,
        departmentId: 'den',
        waiting: const <String, int>{},
      );
      expect(p.firstAvailable?.doctor.id, 'd2');
    });

    test('nobody of the specialty is on shift today: the app picks nobody', () {
      final DoctorPicker p = _picker(walkIn: true, departmentId: 'skin');
      expect(_ids(p), <String>['d3']);
      expect(p.firstAvailable, isNull);
    });
  });
}
