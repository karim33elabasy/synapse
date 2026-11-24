import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/builtin_tags.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/features/tags/data/local_tags_datasource.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';
import 'package:synapse/features/tags/domain/rules/tag_rules.dart';

import '../../helpers/test_database.dart';
import 'tags_test_seed.dart';

/// A person's tag is one row with the server's id; removing it uploads a delete that names who.
/// The old flags became tags with the same ids (T037).
void main() {
  late TestDatabase t;
  late LocalTagsDatasource tags;
  late TagsSeed seed;
  const TemporaryIdentity identity = TemporaryIdentity();

  setUp(() async {
    t = await TestDatabase.open();
    tags = LocalTagsDatasource(db: t.db, identity: identity, clock: t.clock);
    seed = TagsSeed(t.db);
    await seed.person('c1');
  });

  tearDown(() => t.dispose());

  test('add then remove a tag', () async {
    await seed.tag('g1', name: 'VIP');
    const PersonTagParams p = PersonTagParams(contactId: 'c1', tagId: 'g1');
    final String id = TagRules.contactTagId(identity.orgId, 'c1', 'g1');
    expect(id, isNot(TagRules.contactTagId(identity.orgId, 'c1', 'g2')));

    await tags.tagPerson(p);
    await tags.tagPerson(p);
    expect(await t.db.getAll('SELECT id FROM contact_tags'), <DbRow>[
      <String, Object?>{'id': id},
    ]);

    await tags.untagPerson(p);
    expect(await t.db.getAll('SELECT id FROM contact_tags'), isEmpty);
    final List<DbRow> ops = await t.db.getAll(
      "SELECT data FROM ps_crud WHERE data LIKE '%DELETE%'",
    );
    expect(ops, hasLength(1));
    expect(ops.single['data'], contains(identity.memberId));
  });

  test('a temporary tag takes its days and is gone from the person once it ends', () async {
    await seed.tag('tmp', name: 'Instalments', kind: 'temporary', days: 1);
    await tags.tagPerson(const PersonTagParams(contactId: 'c1', tagId: 'tmp'));
    final List<PersonTagEntity> now = await tags.personTags('c1');
    expect(now.where((PersonTagEntity x) => !x.isComputed).single.expiresAt, isNotNull);

    t.clock.current = t.clock.current.add(const Duration(days: 1, minutes: 1));
    expect((await tags.personTags('c1')).where((PersonTagEntity x) => !x.isComputed), isEmpty);
  });

  test('archived and computed tags cannot be put on; the 101st tag is refused', () async {
    await seed.tag('old', archivedAt: '2026-10-01T00:00:00.000Z');
    expect(
      () => tags.tagPerson(const PersonTagParams(contactId: 'c1', tagId: 'old')),
      throwsA(isA<NotAllowedFailure>()),
    );
    expect(
      () => tags.tagPerson(const PersonTagParams(contactId: 'c1', tagId: 'rule:is_lead')),
      throwsA(isA<NotAllowedFailure>()),
    );
    for (int i = 0; i < TagRules.maxPerPerson; i++) {
      await seed.onPerson('c1', 'x$i');
    }
    await seed.tag('one_more');
    expect(
      () => tags.tagPerson(const PersonTagParams(contactId: 'c1', tagId: 'one_more')),
      throwsA(
        isA<ValidationFailure>().having(
          (ValidationFailure f) => f.messageKey,
          'message',
          TagStrings.pickerLimitReached,
        ),
      ),
    );
  });

  test(
    'a person who had a flag shows it as a tag (the server copied flags with their ids)',
    () async {
      // copy_flags_to_tags(): patient_flags -> tags (same id), contact_flags -> contact_tags.
      final String checkPhone = BuiltinTags.checkPhoneIdOf(identity.orgId);
      await seed.tag(checkPhone, name: 'Check phone');
      await seed.tag('vip', name: 'VIP');
      await seed.onPerson('c1', checkPhone);
      await seed.onPerson('c1', 'vip');
      // An older PC still writes the old flag tables; the screens no longer read them.
      await t.db.writeTransaction((DbTransaction tx) async {
        await tx.insert('patient_flags', <String, Object?>{'id': 'f-old', 'name': 'Old flag'});
        await tx.insert('contact_flags', <String, Object?>{'contact_id': 'c1', 'flag_id': 'f-old'});
      });

      final List<PersonTagEntity> stored = <PersonTagEntity>[
        for (final PersonTagEntity x in await tags.personTags('c1'))
          if (!x.isComputed) x,
      ];
      expect(stored.map((PersonTagEntity x) => x.tag.nameEn), <String>['Check phone', 'VIP']);
      expect(stored.first.tag.builtIn, BuiltinTags.checkPhone);
      expect(stored.last.tag.builtIn, isNull);
    },
  );

  test('a new clinic tag gets a stable key; a second one with the same name is refused', () async {
    final String id = await tags.saveTag(const SaveTagParams(nameEn: 'Interested in implants'));
    final DbRow? row = await t.db.getOptional(
      'SELECT key, owner, kind FROM tags WHERE id = ?',
      <Object?>[id],
    );
    expect(row!['key'], matches(RegExp(r'^interested_in_implants_[0-9a-f]{6}$')));
    expect(row['owner'], 'clinic');
    expect(
      () => tags.saveTag(const SaveTagParams(nameEn: ' interested in IMPLANTS ')),
      throwsA(isA<ValidationFailure>()),
    );
    await tags.setArchived(ArchiveTagParams(id: id, archived: true));
    final List<TagEntity> live = await tags.watchCatalogue().first;
    expect(live.where((TagEntity x) => x.id == id), isEmpty);
    final List<TagEntity> all = await tags.watchCatalogue(includeArchived: true).first;
    expect(all.firstWhere((TagEntity x) => x.id == id).isArchived, isTrue);
  });
}
