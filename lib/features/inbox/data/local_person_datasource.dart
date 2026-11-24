import 'dart:async';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/booking_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/visits_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/inbox/data/inbox_models.dart';
import 'package:synapse/features/inbox/data/inbox_sql.dart';
import 'package:synapse/features/inbox/domain/entities/ad_touch_entity.dart';
import 'package:synapse/features/inbox/domain/entities/identity_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/rules/inbox_rules.dart';

/// The person pane on this PC: who the person is, their tags, and the tag picker's choices. Tags
/// are written locally and upload through `tag_contact` / `untag_contact_row`.
class LocalPersonDatasource {
  const LocalPersonDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  static const String _at = CommonCols.updatedAt;

  /// Recomputed whenever the person, their identity, tags, visits or appointments change.
  Stream<InboxPerson?> watchPerson(String contactId) => db
      .watch(
        // One live query over every table the pane reads, so any change refreshes it.
        'SELECT (SELECT COUNT(*) FROM ${Tables.contactTags} '
        'WHERE ${ContactTagsCols.contactId} = ?) AS t, '
        '(SELECT MAX($_at) FROM ${Tables.contacts} WHERE ${CommonCols.id} = ?) AS c, '
        '(SELECT MAX($_at) FROM ${Tables.channelIdentities} '
        'WHERE ${ChannelIdentitiesCols.contactId} = ?) AS i, '
        '(SELECT COUNT(*) FROM ${Tables.visits} WHERE ${VisitsCols.contactId} = ?) AS v, '
        '(SELECT MAX($_at) FROM ${Tables.appointments} '
        'WHERE ${AppointmentsCols.contactId} = ?) AS a, '
        '(SELECT COUNT(*) FROM ${Tables.leadLinks} WHERE ${LeadLinksCols.leadId} = ?) AS l',
        parameters: <Object?>[contactId, contactId, contactId, contactId, contactId, contactId],
      )
      .asyncMap((_) => _person(contactId));

  Future<InboxPerson?> _person(String contactId) async {
    final DbRow? p = await db.getOptional(InboxSql.person, <Object?>[contactId]);
    if (p == null) {
      return null;
    }
    final DbRow? i = await db.getOptional(InboxSql.identityOf, <Object?>[contactId]);
    final List<DbRow> tags = await db.getAll(InboxSql.personTags, <Object?>[contactId]);
    final DbRow? visit = await db.getOptional(InboxSql.lastVisit, <Object?>[contactId]);
    final DateTime today = clock.now().toLocal();
    final String day =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
    final DbRow? next = await db.getOptional(InboxSql.nextAppointment, <Object?>[contactId, day]);
    // A link of this lead to a patient made on this PC, not yet back from the clinic.
    final DbRow? link = await db.getOptional(
      'SELECT 1 FROM ${Tables.leadLinks} WHERE ${LeadLinksCols.leadId} = ? LIMIT 1',
      <Object?>[contactId],
    );
    final ChannelIdentityEntity? identityRow = i == null ? null : InboxModels.identity(i);
    final String? touchId = p['touch_id'] as String?;
    final Object? lastAt = visit?['at'];
    return InboxPerson(
      contactId: contactId,
      name: (p['full_name'] as String?) ?? '',
      phone: (p['phone'] as String?) ?? identityRow?.address ?? '',
      code: p['code'] as String?,
      isLead: p['lifecycle'] == InboxCodes.lifecycleLead,
      temperature: InboxTemperature.fromValue(p['temperature'] as String?),
      doNotMessage: p['dnm'] == 1 || (identityRow?.permissionWithdrawn ?? false),
      identity: identityRow,
      firstTouch: touchId == null
          ? null
          : AdTouchEntity(
              id: touchId,
              adId: p['ad_id'] as String?,
              headline: p['headline'] as String?,
              touchedAt:
                  InboxModels.date(p['touched_at']) ??
                  DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
            ),
      tags: <PersonTag>[
        for (final DbRow t in tags)
          PersonTag(
            tagId: t['tag_id']! as String,
            nameEn: (t['name_en'] as String?) ?? '',
            nameAr: t['name_ar'] as String?,
            colorIndex: (t['color_index'] as num?)?.toInt(),
            expiresAt: InboxModels.date(t['expires_at']),
          ),
      ],
      lastVisit: lastAt is String && lastAt.length >= 10 ? lastAt.substring(0, 10) : null,
      nextAppointment: next?['day'] as String?,
      linkWaiting: link != null && p['lifecycle'] == InboxCodes.lifecycleLead,
    );
  }

  String get _device {
    try {
      return identity.deviceId;
    } on Object {
      return '';
    }
  }

  Stream<List<TagChoice>> watchTagChoices() {
    final String since = clock.now().subtract(const Duration(days: 30)).toUtc().toIso8601String();
    return db
        .watch(InboxSql.tagChoices, parameters: <Object?>[_device])
        .map(
          (List<DbRow> rows) => <TagChoice>[
            for (final DbRow r in rows)
              TagChoice(
                id: r['id']! as String,
                nameEn: (r['name_en'] as String?) ?? '',
                nameAr: r['name_ar'] as String?,
                colorIndex: (r['color_index'] as num?)?.toInt(),
                ownerSynapse: r['owner'] == 'synapse',
                system: r['kind'] == 'system' || r['owner'] == 'system',
                temporaryDays: r['kind'] == 'temporary'
                    ? ((r['default_days'] as num?)?.toInt() ?? 30)
                    : null,
                recent:
                    (r['used_here'] is String) && (r['used_here']! as String).compareTo(since) >= 0,
                peopleCount: (r['people'] as num?)?.toInt() ?? 0,
              ),
          ],
        );
  }

  /// One active row per person and tag, with the same id as on the server; adding a tag the
  /// person already has changes nothing.
  Future<void> addTag(TagParams p) => db.writeTransaction((DbTransaction tx) async {
    final String id = InboxRules.contactTagId(identity.orgId, p.contactId, p.tagId);
    final DateTime now = clock.now().toUtc();
    final String? expires = p.days == null
        ? null
        : now.add(Duration(days: p.days!)).toIso8601String();
    final DbRow? existing = await tx.getOptional(
      'SELECT ${CommonCols.id} FROM ${Tables.contactTags} WHERE ${CommonCols.id} = ?',
      <Object?>[id],
    );
    if (existing != null) {
      return;
    }
    await tx.insert(Tables.contactTags, <String, Object?>{
      CommonCols.id: id,
      ContactTagsCols.contactId: p.contactId,
      ContactTagsCols.tagId: p.tagId,
      ContactTagsCols.addedByKind: 'member',
      ContactTagsCols.addedBy: identity.memberId,
      ContactTagsCols.addedAt: now.toIso8601String(),
      ContactTagsCols.expiresAt: expires,
    });
  });

  Future<void> removeTag(TagParams p) => db.writeTransaction((DbTransaction tx) async {
    final String id = InboxRules.contactTagId(identity.orgId, p.contactId, p.tagId);
    final DbRow? existing = await tx.getOptional(
      'SELECT ${CommonCols.id} FROM ${Tables.contactTags} WHERE ${CommonCols.id} = ?',
      <Object?>[id],
    );
    if (existing != null) {
      await tx.deleteEnded(Tables.contactTags, id);
    }
  });

  Future<List<SharedPerson>> sharedPeople(String conversationId) async {
    final List<DbRow> rows = await db.getAll(InboxSql.sharedPeople, <Object?>[conversationId]);
    return <SharedPerson>[
      for (final DbRow r in rows)
        SharedPerson(
          id: r['id']! as String,
          name: (r['full_name'] as String?) ?? '',
          code: r['code'] as String?,
        ),
    ];
  }
}
