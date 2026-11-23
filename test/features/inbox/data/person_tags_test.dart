import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/features/inbox/data/local_person_datasource.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';

import '../../../helpers/test_database.dart';

/// A person's tag is one row with the server's id; removing it uploads a delete that names who.
void main() {
  test('add then remove a tag', () async {
    final TestDatabase t = await TestDatabase.open();
    addTearDown(t.dispose);
    const TemporaryIdentity identity = TemporaryIdentity();
    final LocalPersonDatasource person = LocalPersonDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
    );
    const TagParams p = TagParams(contactId: 'c1', tagId: 'g1');
    final String id = InboxRules.contactTagId(identity.orgId, 'c1', 'g1');
    // _uuid_v5(org || 'contact_tag|' || contact || '|' || tag) with the app's fixed namespace.
    expect(id, InboxRules.contactTagId(identity.orgId, 'c1', 'g1'));
    expect(id, isNot(InboxRules.contactTagId(identity.orgId, 'c1', 'g2')));

    await person.addTag(p);
    await person.addTag(p);
    expect(await t.db.getAll('SELECT id FROM contact_tags'), <DbRow>[
      <String, Object?>{'id': id},
    ]);

    await person.removeTag(p);
    expect(await t.db.getAll('SELECT id FROM contact_tags'), isEmpty);
    final List<DbRow> ops = await t.db.getAll(
      "SELECT data FROM ps_crud WHERE data LIKE '%DELETE%'",
    );
    expect(ops, hasLength(1));
    expect(ops.single['data'], contains(identity.memberId));
  });
}
