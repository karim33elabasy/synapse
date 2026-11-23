import 'package:synapse/core/db/app_database.dart';

/// Rows as sync would bring them: two people who wrote on WhatsApp (specs/016).
abstract final class InboxSeed {
  static const String sara = 'c0000000-0000-4000-8000-000000000001';
  static const String omar = 'c0000000-0000-4000-8000-000000000002';
  static const String cvSara = 'cv000000-0000-4000-8000-000000000001';
  static const String cvOmar = 'cv000000-0000-4000-8000-000000000002';
  static const String me = '00000000-0000-4000-8000-000000000003';

  static Future<void> _row(DbTransaction tx, String table, Map<String, Object?> row) =>
      tx.executeLocal(
        'INSERT INTO $table (${row.keys.join(', ')}) '
        'VALUES (${List<String>.filled(row.length, '?').join(', ')})',
        row.values.toList(),
      );

  /// Sara waits since 10:00 (window open, from an ad); Omar was answered by [me] yesterday.
  static Future<void> seed(AppDatabase db, {required DateTime now}) =>
      db.writeTransaction((DbTransaction tx) async {
        String at(Duration ago) => now.subtract(ago).toUtc().toIso8601String();
        await _row(tx, 'contacts', <String, Object?>{
          'id': sara,
          'full_name': 'Sara Ibrahim',
          'phone_e164': '+201005550142',
          'lifecycle': 'lead',
          'temperature': 'hot',
          'search_text': 'sara ibrahim 201005550142',
          'first_touch_id': 't1',
        });
        await _row(tx, 'contacts', <String, Object?>{
          'id': omar,
          'full_name': 'Omar Sherif',
          'phone_e164': '+201005550199',
          'lifecycle': 'active',
          'temperature': 'warm',
          'search_text': 'omar sherif 201005550199',
        });
        await _row(tx, 'channel_identities', <String, Object?>{
          'id': 'i1',
          'channel': 'whatsapp',
          'address': '+201005550142',
          'contact_id': sara,
          'wa_state': 'confirmed',
          'engagement': 'engaged',
        });
        await _row(tx, 'channel_identities', <String, Object?>{
          'id': 'i2',
          'channel': 'whatsapp',
          'address': '+201005550199',
          'contact_id': omar,
          'wa_state': 'confirmed',
        });
        await _row(tx, 'ad_touches', <String, Object?>{
          'id': 't1',
          'contact_id': sara,
          'ad_id': 'ad1',
          'headline': 'Implants offer',
          'touched_at': at(const Duration(hours: 3)),
        });
        await _row(tx, 'conversations', <String, Object?>{
          'id': cvSara,
          'identity_id': 'i1',
          'contact_id': sara,
          'last_message_at': at(const Duration(minutes: 10)),
          'last_message_preview': 'How much is it?',
          'last_direction': 'in',
          'waiting_since': at(const Duration(minutes: 40)),
          'window_ends_at': now.add(const Duration(hours: 23)).toUtc().toIso8601String(),
          'free_ends_at': now.add(const Duration(days: 2)).toUtc().toIso8601String(),
          'unread_count': 2,
          'first_touch_id': 't1',
        });
        await _row(tx, 'conversations', <String, Object?>{
          'id': cvOmar,
          'identity_id': 'i2',
          'contact_id': omar,
          'last_message_at': at(const Duration(hours: 20)),
          'last_message_preview': 'See you on Saturday',
          'last_direction': 'out',
          'window_ends_at': now.add(const Duration(hours: 2)).toUtc().toIso8601String(),
          'unread_count': 0,
        });
        final List<(String, String, String, String, Duration, String?)> messages =
            <(String, String, String, String, Duration, String?)>[
              (
                'm1',
                cvSara,
                'in',
                'Good evening, I saw the implants ad',
                const Duration(minutes: 40),
                null,
              ),
              ('m2', cvSara, 'in', 'How much is it?', const Duration(minutes: 10), null),
              ('m3', cvOmar, 'in', 'Can I come Saturday?', const Duration(hours: 21), null),
              ('m4', cvOmar, 'out', 'See you on Saturday', const Duration(hours: 20), me),
            ];
        for (final (String id, String cv, String dir, String body, Duration ago, String? by)
            in messages) {
          await _row(tx, 'messages', <String, Object?>{
            'id': id,
            'conversation_id': cv,
            'direction': dir,
            'kind': 'text',
            'body': body,
            'sent_via': 'api',
            'state': dir == 'in' ? 'received' : 'read',
            'sender_member_id': by,
            'occurred_at': at(ago),
          });
        }
      });
}
