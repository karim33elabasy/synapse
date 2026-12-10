import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/cols/contacts_cols.dart';
import 'package:synapse/core/utils/deterministic_id.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/rules/merge_rule.dart';

PatientEntity _p(
  String id, {
  DateTime? at,
  String? mergedInto,
  String phone = '+201000000001',
  String? phone2,
  String? notes,
}) => PatientEntity(
  id: id,
  code: 'C-$id',
  fullName: 'Name',
  phone: phone,
  phone2: phone2,
  notes: notes,
  mergedIntoId: mergedInto,
  createdAt: at ?? DateTime.utc(2025),
  updatedAt: DateTime.utc(2025),
);

void main() {
  final Map<String, dynamic> j =
      jsonDecode(
            File('specs/009-full-patient-profile/contracts/merge-cases.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  test('uuid pairs match DeterministicId.global', () {
    for (final Map<String, dynamic> p in (j['uuid_pairs'] as List<dynamic>).cast()) {
      expect(DeterministicId.global(p['key'] as String), p['uuid'], reason: p['key'] as String);
    }
  });

  group('survivor', () {
    for (final Map<String, dynamic> c in (j['survivor_cases'] as List<dynamic>).cast()) {
      test(c['note'] as String, () {
        final Map<String, dynamic> a = c['a'] as Map<String, dynamic>;
        final Map<String, dynamic> b = c['b'] as Map<String, dynamic>;
        final PatientEntity pa = _p(
          a['id'] as String,
          at: DateTime.parse(a['created_at'] as String),
        );
        final PatientEntity pb = _p(
          b['id'] as String,
          at: DateTime.parse(b['created_at'] as String),
        );
        expect(MergeRule.survivor(pa, pb), c['survivor']);
        expect(MergeRule.survivor(pb, pa), c['survivor']);
        expect(DeterministicId.global(MergeRule.mergeKey(pa.id, pb.id)), c['merge_id']);
        expect(DeterministicId.global(MergeRule.mergeKey(pb.id, pa.id)), c['merge_id']);
      });
    }
  });

  group('blockers', () {
    for (final Map<String, dynamic> c in (j['blocker_cases'] as List<dynamic>).cast()) {
      test(c['note'] as String, () {
        final String a = c['a'] as String;
        final String b = c['b'] as String;
        final Map<String, String> open =
            ((c['open_tickets'] as Map<String, dynamic>?) ?? <String, dynamic>{}).cast();
        final List<String> got = MergeRule.blockers(
          _p(a, mergedInto: c['a_merged_into'] as String?),
          _p(b, mergedInto: c['b_merged_into'] as String?),
          open,
        ).map((MergeBlocker x) => x.kind.name).toList();
        expect(got, c['blockers']);
      });
    }
  });

  group('fields and apply', () {
    test('equal fields are hidden', () {
      expect(MergeRule.fields(_p('a'), _p('b')), isEmpty);
    });

    test('a dropped phone goes to phone2 when empty', () {
      final PatientEntity s = _p('a');
      final PatientEntity m = _p('b', phone: '+201000000002');
      final Map<String, MergeSide> pick = <String, MergeSide>{
        ContactsCols.phoneE164: MergeSide.merged,
      };
      final Map<String, Object?> out = MergeRule.apply(s, m, pick);
      expect(out[ContactsCols.phoneE164], '+201000000002');
      expect(out[ContactsCols.phone2], '+201000000001');
    });

    test('a dropped phone goes to the notes when phone2 is taken', () {
      final PatientEntity s = _p('a', phone2: '+201000000009');
      final PatientEntity m = _p('b', phone: '+201000000002');
      final Map<String, Object?> out = MergeRule.apply(s, m, <String, MergeSide>{
        ContactsCols.phoneE164: MergeSide.merged,
      });
      expect(out[ContactsCols.phone2], '+201000000009');
      expect(out[ContactsCols.notes], 'Old phone: +201000000001');
    });
  });
}
