import 'package:synapse/core/db/app_database.dart';

/// Small rows for the tags tests: people, tags, tags on people, and the rows computed tags read.
class TagsSeed {
  const TagsSeed(this.db);

  final AppDatabase db;

  /// As sync would bring the row (no upload, no stamps).
  static Future<void> row(DbTransaction tx, String table, Map<String, Object?> row) =>
      tx.executeLocal(
        'INSERT INTO $table (${row.keys.join(', ')}) '
        'VALUES (${List<String>.filled(row.length, '?').join(', ')})',
        row.values.toList(),
      );

  Future<void> person(
    String id, {
    String name = 'Person',
    String lifecycle = 'active',
    String? temperature,
    String? firstTouch,
  }) => db.writeTransaction((DbTransaction tx) async {
    await tx.insert('contacts', <String, Object?>{
      'id': id,
      'full_name': name,
      'lifecycle': lifecycle,
      'temperature': ?temperature,
      'first_touch_id': ?firstTouch,
      'search_text': name.toLowerCase(),
    });
  });

  Future<void> tag(
    String id, {
    String name = 'Tag',
    String kind = 'normal',
    String owner = 'clinic',
    int? days,
    String? archivedAt,
  }) => db.writeTransaction((DbTransaction tx) async {
    await tx.insert('tags', <String, Object?>{
      'id': id,
      'key': 'k_$id',
      'name_en': name,
      'color_index': 2,
      'kind': kind,
      'owner': owner,
      'default_days': ?days,
      'archived_at': ?archivedAt,
      'sort': 0,
    });
  });

  /// A tag on a person as the server syncs it down (or as the flags copy left it).
  Future<void> onPerson(String contactId, String tagId, {String? expiresAt}) =>
      db.writeTransaction((DbTransaction tx) async {
        await row(tx, 'contact_tags', <String, Object?>{
          'id': 'ct-$contactId-$tagId',
          'contact_id': contactId,
          'tag_id': tagId,
          'added_by_kind': 'member',
          'added_at': '2026-11-01T09:00:00.000Z',
          'expires_at': ?expiresAt,
        });
      });

  Future<void> identity(
    String contactId, {
    String? lastInboundAt,
    String waState = 'unknown',
    String engagement = 'unknown',
  }) => db.writeTransaction((DbTransaction tx) async {
    await row(tx, 'channel_identities', <String, Object?>{
      'id': 'i-$contactId-$waState',
      'channel': 'whatsapp',
      'address': '+2010$contactId',
      'contact_id': contactId,
      'wa_state': waState,
      'engagement': engagement,
      'last_inbound_at': ?lastInboundAt,
    });
  });

  Future<void> visit(String contactId, String at) => db.writeTransaction((DbTransaction tx) async {
    await row(tx, 'visits', <String, Object?>{
      'id': 'v-$contactId-$at',
      'contact_id': contactId,
      'visited_at': at,
    });
  });

  Future<void> waiting(String contactId) => db.writeTransaction((DbTransaction tx) async {
    await row(tx, 'conversations', <String, Object?>{
      'id': 'cv-$contactId',
      'contact_id': contactId,
      'waiting_since': '2026-11-11T08:00:00.000Z',
      'last_message_at': '2026-11-11T08:00:00.000Z',
    });
  });
}
