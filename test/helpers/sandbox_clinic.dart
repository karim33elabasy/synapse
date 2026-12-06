import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

/// Marks the test clinic as a sandbox (`"sandbox": true` in its settings), which the gallery's
/// write tools require (readiness F2). Adds the clinic row when the database has none.
Future<void> markSandboxClinic(AppDatabase db) async {
  final DbRow? org = await db.getOptional('SELECT id FROM ${Tables.organizations} LIMIT 1');
  await db.writeTransaction((DbTransaction tx) async {
    if (org == null) {
      await tx.executeLocal(
        'INSERT INTO ${Tables.organizations} (id, settings) VALUES (?, ?)',
        <Object?>['00000000-0000-4000-8000-0000000000aa', '{"sandbox":true}'],
      );
    } else {
      await tx.executeLocal(
        "UPDATE ${Tables.organizations} SET settings = json_set(COALESCE(settings, '{}'), "
        "'\$.sandbox', json('true'))",
      );
    }
  });
}
