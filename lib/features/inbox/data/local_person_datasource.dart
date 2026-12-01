import 'dart:async';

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
import 'package:synapse/features/tags/data/local_tags_datasource.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';

/// The person pane on this PC: who the person is and their tags (read through the shared
/// [LocalTagsDatasource]; the pane adds and removes tags with the tags feature's use cases).
class LocalPersonDatasource {
  const LocalPersonDatasource({required this.db, required this.clock, required this.tags});

  final AppDatabase db;
  final ClockService clock;
  final LocalTagsDatasource tags;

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
    final List<PersonTagEntity> stored = <PersonTagEntity>[
      for (final PersonTagEntity t in await tags.personTags(contactId))
        if (!t.isComputed) t,
    ];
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
              formPage: p['channel'] == 'form'
                  ? AdTouchEntity.formPageOf(
                      (p['headline'] as String?) ?? '',
                      (p['source_url'] as String?) ?? '',
                    )
                  : null,
              touchedAt:
                  InboxModels.date(p['touched_at']) ??
                  DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
            ),
      tags: stored,
      lastVisit: lastAt is String && lastAt.length >= 10 ? lastAt.substring(0, 10) : null,
      nextAppointment: next?['day'] as String?,
      linkWaiting: link != null && p['lifecycle'] == InboxCodes.lifecycleLead,
    );
  }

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
