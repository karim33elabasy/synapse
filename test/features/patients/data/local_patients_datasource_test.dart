import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';

import '../../../helpers/patients_harness.dart';

void main() {
  late PatientsHarness h;

  setUp(() async => h = await PatientsHarness.open());
  tearDown(() => h.dispose());

  Future<List<DbRow>> rows(String table) => h.t.db.getAll('SELECT * FROM $table');

  group('register', () {
    test('inserts one stamped contact with a code and one contact_created event', () async {
      final PatientModel p = await h.add('  Mona   Ali ', '01012345678');
      expect(p.code, 'LOC-A-000001');
      expect(p.fullName, 'Mona Ali');
      expect(p.phone, '+201012345678');

      final DbRow c = (await rows(Tables.contacts)).single;
      expect(c['source'], 'walk_in');
      expect(c['lifecycle'], 'active');
      expect(c['org_id'], '00000000-0000-4000-8000-000000000001');
      expect(c['first_branch_id'], '00000000-0000-4000-8000-000000000002');
      expect(c['created_by'], '00000000-0000-4000-8000-000000000003');
      expect(c['updated_by'], '00000000-0000-4000-8000-000000000003');
      expect(c['device_id'], '00000000-0000-4000-8000-000000000004');
      expect(c['created_at'], isNotNull);
      expect(c['deleted_at'], isNull);
      expect(c['search_text'], 'mona ali 201012345678 01012345678 loc-a-000001');

      final DbRow e = (await rows(Tables.events)).single;
      expect(e['event_type_key'], 'contact_created');
      expect(e['contact_id'], p.id);
      expect(e['source'], 'manual');
    });

    test('numbers are sequential and never repeat', () async {
      final Set<String> codes = <String>{};
      for (int i = 0; i < 25; i++) {
        codes.add((await h.add('Patient $i', '01012345678')).code);
      }
      expect(codes.length, 25);
      expect(codes.contains('LOC-A-000025'), isTrue);
    });

    test('a lost counter is rebuilt from existing patients', () async {
      await h.add('A One', '01012345678');
      await h.add('B Two', '01012345678');
      await h.t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal('DELETE FROM ${Tables.localCounters}');
      });
      await h.numbering.reconcile();
      expect((await h.add('C Three', '01012345678')).code, 'LOC-A-000003');
    });

    test('a failure inside the transaction leaves no row and burns no number', () async {
      await expectLater(
        h.t.db.writeTransaction((DbTransaction tx) async {
          await h.numbering.nextPatientCode(tx);
          throw StateError('boom');
        }),
        throwsA(anything),
      );
      expect(await rows(Tables.contacts), isEmpty);
      expect((await h.add('First', '01012345678')).code, 'LOC-A-000001');
    });
  });

  group('search', () {
    setUp(() async {
      await h.add('أحمد مصطفى', '01012345678');
      h.tick();
      await h.add('فاطمة الزهراء', '01198765432');
      h.tick();
      await h.add('Mohamed Ahmed', '01234567890');
      h.tick();
      await h.add('Ahmed Samir', '01555555555');
    });

    Future<List<String>> find(String q) async {
      return (await h.ds.watchPatients(query: q, limit: 50).first)
          .map((PatientSummaryModel p) => p.fullName)
          .toList();
    }

    test('empty query lists most recently changed first', () async {
      expect((await find('')).first, 'Ahmed Samir');
      expect((await find('')).length, 4);
    });

    test('Arabic name typed without hamza or alef maqsura', () async {
      expect(await find('احمد مصطفي'), <String>['أحمد مصطفى']);
      expect(await find('فاطمه'), <String>['فاطمة الزهراء']);
    });

    test('Latin name ignores case; starts-with ranks before word-starts-with', () async {
      expect(await find('ahmed'), <String>['Ahmed Samir', 'Mohamed Ahmed']);
    });

    test('any part of a phone, in national form', () async {
      expect(await find('5432'), <String>['فاطمة الزهراء']);
      expect(await find('0101234'), <String>['أحمد مصطفى']);
    });

    test('every word is looked for, in any order and across spaces (specs/031 F-01)', () async {
      h.tick();
      await h.add('محمد أحمد علي', '01011112222');
      h.tick();
      await h.add('عبد الله حسن', '01033334444');
      expect(await find('محمد علي'), <String>['محمد أحمد علي']);
      expect(await find('علي محمد'), <String>['محمد أحمد علي']);
      expect(await find('عبدالله'), <String>['عبد الله حسن']);
      expect(await find('ahmed mohamed'), <String>['Mohamed Ahmed']);
      expect(await find('ahmed zzz'), isEmpty);
    });

    test('a phone typed with spaces, dashes, +20 or 0020 (specs/031 F-01)', () async {
      expect(await find('010 1234 5678'), <String>['أحمد مصطفى']);
      expect(await find('+20 101 234 5678'), <String>['أحمد مصطفى']);
      expect(await find('0020-101-234-5678'), <String>['أحمد مصطفى']);
      expect(await find('ahmed 0155'), <String>['Ahmed Samir']);
    });

    test(
      'a number lists its primary owner first, people reached through it last (specs/031 F-10)',
      () async {
        final mother = await h.add('Salma Ali', '01099887766');
        h.tick();
        final son = await h.add('Youssef Karim', '01099887766', familyOf: mother.id);
        await h.t.db.writeTransaction((DbTransaction tx) async {
          await tx.update(Tables.contacts, son.id, <String, Object?>{'phone_relation': 'son'});
        });
        await h.t.db.writeTransaction(
          (DbTransaction tx) => tx.executeLocal(
            'INSERT INTO ${Tables.phoneOwners} (id, phone_e164, contact_id) VALUES (?, ?, ?)',
            <Object?>['owner1', mother.phone, mother.id],
          ),
        );
        h.tick();
        // The son was changed last, so without the rule he would come first.
        await h.t.db.writeTransaction(
          (DbTransaction tx) => tx.update(Tables.contacts, son.id, <String, Object?>{'area': 'x'}),
        );
        expect(await find('01099887766'), <String>['Salma Ali', 'Youssef Karim']);
      },
    );

    test('part of the patient number', () async {
      expect(await find('a-000003'), <String>['Mohamed Ahmed']);
    });

    test('limit is respected and % is not a wildcard', () async {
      expect((await h.ds.watchPatients(query: 'a', limit: 2).first).length, 2);
      expect(await find('%'), isEmpty);
    });

    test('the list updates by itself when a patient is added', () async {
      final List<int> sizes = <int>[];
      final sub = h.ds.watchPatients(query: '', limit: 50).listen((List<PatientSummaryModel> l) {
        sizes.add(l.length);
      });
      await Future<void>.delayed(const Duration(milliseconds: 100));
      await h.add('New Person', '01000000001');
      await Future<void>.delayed(const Duration(milliseconds: 300));
      await sub.cancel();
      expect(sizes.first, 4);
      expect(sizes.last, 5);
    });
  });

  group('family', () {
    test('findByPhone returns everyone on the number and honours exceptPatientId', () async {
      final PatientModel mona = await h.add('Mona', '01012345678');
      await h.add('Omar', '01012345678');
      await h.add('Other', '01112345678');
      final PhoneNumber phone = PhoneUtil.parse('01012345678')!;
      expect((await h.ds.findByPhone(phone: phone)).length, 2);
      expect(
        (await h.ds.findByPhone(phone: phone, exceptPatientId: mona.id)).single.fullName,
        'Omar',
      );
    });

    test('family member with no existing family links everyone on the phone', () async {
      final PatientModel mona = await h.add('Mona', '01012345678');
      final PatientModel omar = await h.add('Omar', '01012345678', familyOf: mona.id);
      final List<DbRow> c = await rows(Tables.contacts);
      expect(c.map((DbRow r) => r['family_id']).toSet().length, 1);
      expect(c.first['family_id'], isNotNull);
      expect(omar.familyId, isNotNull);
      expect(omar.code, 'LOC-A-000002');

      final List<DbRow> monaEvents = await h.t.db.getAll(
        'SELECT * FROM ${Tables.events} WHERE contact_id = ? AND event_type_key = ?',
        <Object?>[mona.id, 'contact_updated'],
      );
      expect(jsonDecode(monaEvents.single['data']! as String), <String, dynamic>{
        'reason': 'family_link',
      });

      expect((await h.ds.watchFamilyMembers(patientId: omar.id).first).single.fullName, 'Mona');
      expect((await h.ds.watchFamilyMembers(patientId: mona.id).first).single.fullName, 'Omar');
    });

    test('joining an existing family changes no existing row', () async {
      final PatientModel mona = await h.add('Mona', '01012345678');
      await h.add('Omar', '01012345678', familyOf: mona.id);
      final int eventsBefore = (await rows(Tables.events)).length;
      final PatientModel sara = await h.add('Sara', '01012345678', familyOf: mona.id);
      expect((await rows(Tables.events)).length, eventsBefore + 1);
      expect((await h.ds.watchFamilyMembers(patientId: sara.id).first).length, 2);
    });

    test('a patient without a family has no members', () async {
      final PatientModel p = await h.add('Solo', '01012345678');
      expect(await h.ds.watchFamilyMembers(patientId: p.id).first, isEmpty);
    });
  });

  group('update', () {
    late PatientModel p;

    setUp(() async {
      p = await h.add('Ahmd Mostafa', '01012345678');
      h.tick();
    });

    UpdatePatientParams params({
      String name = 'Ahmd Mostafa',
      String phone = '01012345678',
      String? phone2,
      PatientGender? gender,
      DateTime? birthDate,
      int? age,
      String? area,
      String? notes,
    }) {
      return UpdatePatientParams(
        id: p.id,
        fullName: name,
        phoneInput: phone,
        phone2Input: phone2,
        gender: gender,
        birthDate: birthDate,
        ageYears: age,
        area: area,
        notes: notes,
      );
    }

    test('changes only what changed and writes one event listing those columns', () async {
      final PatientModel after = await h.ds.updatePatient(
        params: params(name: 'Ahmed Mostafa', gender: PatientGender.male, area: 'Maadi'),
      );
      expect(after.fullName, 'Ahmed Mostafa');
      expect(after.code, p.code);
      expect(after.createdAt, p.createdAt);
      expect(after.updatedAt.isAfter(p.updatedAt), isTrue);

      final List<DbRow> events = await h.t.db.getAll(
        'SELECT * FROM ${Tables.events} WHERE event_type_key = ?',
        <Object?>['contact_updated'],
      );
      final Map<String, dynamic> data =
          jsonDecode(events.single['data']! as String) as Map<String, dynamic>;
      final Map<String, dynamic> changes = data['changes'] as Map<String, dynamic>;
      expect(changes.keys.toSet(), <String>{'full_name', 'gender', 'area'});
      expect(changes['full_name'], <String, dynamic>{
        'from': 'Ahmd Mostafa',
        'to': 'Ahmed Mostafa',
      });
      expect(changes.containsKey('search_text'), isFalse);

      final DbRow row = (await rows(Tables.contacts)).single;
      expect(row['search_text'], contains('ahmed mostafa'));
    });

    test('nothing changed: no write and no event', () async {
      final PatientModel after = await h.ds.updatePatient(params: params());
      expect(after.updatedAt, p.updatedAt);
      expect((await rows(Tables.events)).length, 1);
    });

    test('age is stored as an estimated birth date and stays stable on re-save', () async {
      final PatientModel a = await h.ds.updatePatient(params: params(age: 34));
      expect(a.birthDate, DateTime.utc(1992, 7));
      expect(a.isBirthDateEstimate, isTrue);
      expect(a.ageYears(h.t.clock.now()), 34);
      final int events = (await rows(Tables.events)).length;
      await h.ds.updatePatient(params: params(age: 34));
      expect((await rows(Tables.events)).length, events);
    });

    test('an exact birth date clears the estimate flag', () async {
      await h.ds.updatePatient(params: params(age: 34));
      final PatientModel b = await h.ds.updatePatient(
        params: params(birthDate: DateTime.utc(1992, 3, 5)),
      );
      expect(b.birthDate, DateTime.utc(1992, 3, 5));
      expect(b.isBirthDateEstimate, isFalse);
    });

    test('second phone is searchable; clearing optional fields stores null', () async {
      await h.ds.updatePatient(
        params: params(phone2: '01112223334', notes: 'note'),
      );
      expect((await h.ds.watchPatients(query: '2223334', limit: 5).first).single.id, p.id);
      final PatientModel cleared = await h.ds.updatePatient(params: params());
      expect(cleared.phone2, isNull);
      expect(cleared.notes, isNull);
    });

    test('watchPatient emits the new value; history is newest first', () async {
      await h.ds.updatePatient(params: params(name: 'Ahmed Mostafa'));
      expect((await h.ds.watchPatient(id: p.id).first).fullName, 'Ahmed Mostafa');
      final List<PatientHistoryEntryEntity> hist = await h.ds
          .watchPatientHistory(patientId: p.id)
          .first;
      expect(hist.map((PatientHistoryEntryEntity e) => e.type).toList(), <PatientHistoryType>[
        PatientHistoryType.detailsChanged,
        PatientHistoryType.registered,
      ]);
      expect(hist.first.changedFields, <String>['full_name']);
    });

    test('a history line says what changed (old to new) and who changed it (F51)', () async {
      await h.t.db.writeTransaction((DbTransaction tx) async {
        await tx.executeLocal(
          'INSERT INTO ${Tables.members} (id, display_name) VALUES (?, ?)',
          <Object?>['00000000-0000-4000-8000-000000000003', 'Sara Reception'],
        );
      });
      await h.ds.updatePatient(
        params: params(name: 'Ahmed Mostafa', area: 'Nasr City'),
      );
      final List<PatientHistoryEntryEntity> hist = await h.ds
          .watchPatientHistory(patientId: p.id)
          .first;
      final PatientHistoryEntryEntity e = hist.first;
      expect(e.actorName, 'Sara Reception');
      final Map<String, PatientFieldChange> by = <String, PatientFieldChange>{
        for (final PatientFieldChange c in e.changes) c.field: c,
      };
      expect(by['full_name']!.from, 'Ahmd Mostafa');
      expect(by['full_name']!.to, 'Ahmed Mostafa');
      expect(by['area']!.from, isNull);
      expect(by['area']!.to, 'Nasr City');
      // The registration line has no change list.
      expect(hist.last.changes, isEmpty);
    });

    test('unknown id: watch and update report not found', () async {
      await expectLater(h.ds.watchPatient(id: 'nope').first, throwsA(isA<NotFoundException>()));
      final result = await h.repo.updatePatient(
        params: const UpdatePatientParams(id: 'nope', fullName: 'Xx', phoneInput: '01012345678'),
      );
      expect(result.fold((Failure f) => f, (_) => null), isA<NotFoundFailure>());
      final watched = await h.repo.watchPatient(id: 'nope').first;
      expect(watched.fold((Failure f) => f, (_) => null), isA<NotFoundFailure>());
    });
  });
}
