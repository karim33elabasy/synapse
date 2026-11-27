import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/builtin_tags.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/tags/data/tags_sql.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';
import 'package:synapse/features/tags/domain/rules/tag_rules.dart';

/// Rows of `tags` and `contact_tags` as entities.
abstract final class TagModels {
  static DateTime? date(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

  static Map<String, String> i18n(Object? v) {
    if (v is! String || v.isEmpty) {
      return const <String, String>{};
    }
    try {
      final Object? d = jsonDecode(v);
      if (d is Map) {
        return <String, String>{
          for (final MapEntry<dynamic, dynamic> e in d.entries)
            if (e.value is String) e.key.toString(): e.value as String,
        };
      }
    } on FormatException {
      // Bad text reads as no translations.
    }
    return const <String, String>{};
  }

  static String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

  static TagEntity tag(DbRow r, {DateTime? recentSince, String? orgId}) {
    final Object? used = r['used_here'];
    final DateTime? usedAt = date(used);
    final String id = r[CommonCols.id]! as String;
    return TagEntity(
      id: id,
      builtIn: orgId == null ? null : BuiltinTags.keyOf(orgId, id),
      key: (r[TagsCols.key] as String?) ?? '',
      nameEn: (r[TagsCols.nameEn] as String?) ?? '',
      nameAr: _text(r[TagsCols.nameAr]),
      descriptionEn: _text(r[TagsCols.descriptionEn]),
      descriptionAr: _text(r[TagsCols.descriptionAr]),
      colorIndex: (r[TagsCols.colorIndex] as num?)?.toInt(),
      departmentId: _text(r[TagsCols.departmentId]),
      departmentName: _text(r['dep_name']),
      departmentNameI18n: i18n(r['dep_i18n']),
      subSpecialty: _text(r[TagsCols.subSpecialty]),
      kind: TagKind.fromValue(r[TagsCols.kind]),
      defaultDays: (r[TagsCols.defaultDays] as num?)?.toInt(),
      stage: _text(r[TagsCols.stage]),
      ruleKey: _text(r[TagsCols.ruleKey]),
      owner: TagOwner.fromValue(r[TagsCols.owner]),
      sort: (r[TagsCols.sort] as num?)?.toInt() ?? 0,
      archivedAt: date(r[TagsCols.archivedAt]),
      exclusiveGroup: _text(r[TagsCols.exclusiveGroup]),
      peopleCount: (r['people'] as num?)?.toInt() ?? 0,
      recent: recentSince != null && usedAt != null && !usedAt.isBefore(recentSince),
    );
  }
}

/// The clinic's tags on this PC, the tags on people, and the catalogue's changes. A person's tag
/// is one `contact_tags` row with the server's id; it uploads through `tag_contact`, and its
/// removal (a hard delete, the one allowed) through `untag_contact_row`. Computed tags are worked
/// out here with [ComputedTagSql] and never written.
class LocalTagsDatasource {
  const LocalTagsDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  String? get _org {
    try {
      return identity.orgId;
    } on Object {
      return null;
    }
  }

  String get _device {
    try {
      return identity.deviceId;
    } on Object {
      return '';
    }
  }

  /// Stored tags followed by the shipped computed tags (a computed row the server ships for a key
  /// takes that key's place).
  Stream<List<TagEntity>> watchCatalogue({bool includeArchived = false}) {
    final DateTime since = clock.now().toUtc().subtract(const Duration(days: 30));
    return db
        .watch(TagsSql.catalogue(archived: includeArchived), parameters: <Object?>[_device])
        .map((List<DbRow> rows) {
          final List<TagEntity> stored = <TagEntity>[
            for (final DbRow r in rows) TagModels.tag(r, recentSince: since, orgId: _org),
          ];
          final Set<String> shippedRows = <String>{
            for (final TagEntity t in stored)
              if (t.isComputed && t.ruleKey != null) t.ruleKey!,
          };
          return <TagEntity>[
            ...stored,
            for (final TagEntity t in ComputedTags.all)
              if (!shippedRows.contains(t.ruleKey)) t,
          ];
        });
  }

  Stream<List<PersonTagEntity>> watchPersonTags(String contactId) => db
      .watch(
        TagsSql.personProbe,
        parameters: <Object?>[contactId, contactId, contactId, contactId, contactId],
      )
      .asyncMap((_) => personTags(contactId));

  /// Stored tags (clinic's first, ended ones left out), then the computed tags that apply.
  Future<List<PersonTagEntity>> personTags(String contactId) async {
    final DateTime now = clock.now();
    final List<DbRow> rows = await db.getAll(TagsSql.personTags, <Object?>[contactId, sqlUtc(now)]);
    final List<PersonTagEntity> out = <PersonTagEntity>[
      for (final DbRow r in rows)
        PersonTagEntity(
          tag: TagModels.tag(r, orgId: _org),
          addedByKind: r['ct_by_kind'] as String?,
          addedBy: r['ct_by'] as String?,
          addedAt: TagModels.date(r['ct_at']),
          expiresAt: TagModels.date(r['ct_expires']),
        ),
    ];
    const List<String> keys = ComputedTags.keys;
    final SqlPart q = ComputedTagSql.forPerson(keys, contactId: contactId, now: now);
    final DbRow? hit = await db.getOptional(q.sql, q.params);
    if (hit != null) {
      for (int i = 0; i < keys.length; i++) {
        if (hit['k$i'] == 1) {
          out.add(PersonTagEntity(tag: ComputedTags.entityOf(keys[i], sort: i)));
        }
      }
    }
    return out;
  }

  /// Adding a tag the person already has changes nothing. A temporary tag ends after
  /// [PersonTagParams.days] (or the tag's own days).
  Future<void> tagPerson(PersonTagParams p) => db.writeTransaction(
    (DbTransaction tx) => tagIn(
      tx,
      orgId: identity.orgId,
      memberId: identity.memberId,
      contactId: p.contactId,
      tagId: p.tagId,
      days: p.days,
      now: clock.now(),
    ),
  );

  /// Puts [tagId] on [contactId] inside the caller's write (another feature's work can tag a
  /// person, as "Wrong number" puts "Check phone"). Refuses computed and archived tags and a 101st
  /// tag, as the server does.
  static Future<void> tagIn(
    DbTransaction tx, {
    required String orgId,
    required String memberId,
    required String contactId,
    required String tagId,
    required DateTime now,
    int? days,
  }) async {
    if (ComputedTags.isComputedId(tagId)) {
      throw const NotAllowedFailure();
    }
    final DbRow? tag = await tx.getOptional(TagsSql.byId, <Object?>[tagId]);
    if (tag == null) {
      throw const NotFoundFailure();
    }
    final TagEntity t = TagModels.tag(tag);
    if (t.isArchived || t.isComputed) {
      throw const NotAllowedFailure();
    }
    final String id = TagRules.contactTagId(orgId, contactId, tagId);
    if (await tx.getOptional(TagsSql.contactTagById, <Object?>[id]) != null) {
      return;
    }
    // One tag per exclusive group: the other one of the group comes off (the server does the same on arrival).
    final String? group = t.exclusiveGroup;
    if (group != null) {
      for (final DbRow r in await tx.getAll(TagsSql.sameGroupOn, <Object?>[
        contactId,
        group,
        tagId,
      ])) {
        await tx.deleteEnded(Tables.contactTags, r[CommonCols.id]! as String);
      }
    }
    final DbRow? n = await tx.getOptional(TagsSql.countOf, <Object?>[contactId]);
    if (((n?['n'] as num?) ?? 0) >= TagRules.maxPerPerson) {
      throw const ValidationFailure(
        field: TagFields.tags,
        messageKey: TagStrings.pickerLimitReached,
      );
    }
    final DateTime at = now.toUtc();
    final int? d = days ?? t.temporaryDays;
    await tx.insert(Tables.contactTags, <String, Object?>{
      CommonCols.id: id,
      ContactTagsCols.contactId: contactId,
      ContactTagsCols.tagId: tagId,
      ContactTagsCols.addedByKind: 'member',
      ContactTagsCols.addedBy: memberId,
      ContactTagsCols.addedAt: at.toIso8601String(),
      ContactTagsCols.expiresAt: d == null ? null : at.add(Duration(days: d)).toIso8601String(),
    });
  }

  /// Removes the person's row (uploads as `untag_contact_row`); a tag they do not have is fine.
  Future<void> untagPerson(PersonTagParams p) => db.writeTransaction((DbTransaction tx) async {
    final String id = TagRules.contactTagId(identity.orgId, p.contactId, p.tagId);
    if (await tx.getOptional(TagsSql.contactTagById, <Object?>[id]) != null) {
      await tx.deleteEnded(Tables.contactTags, id);
    }
  });

  static String? _clean(String? v) {
    final String t = (v ?? '').trim();
    return t.isEmpty ? null : t;
  }

  /// A new clinic tag, or a change to one the clinic owns. Uploads through `merge_row`.
  Future<String> saveTag(SaveTagParams p) => db.writeTransaction((DbTransaction tx) async {
    final String name = p.nameEn.trim();
    if (await tx.getOptional(TagsSql.sameName, <Object?>[name, p.id ?? '']) != null) {
      throw const ValidationFailure(field: TagFields.nameEn, messageKey: TagStrings.formNameTaken);
    }
    final Map<String, Object?> row = <String, Object?>{
      TagsCols.nameEn: name,
      TagsCols.nameAr: _clean(p.nameAr),
      TagsCols.descriptionEn: _clean(p.descriptionEn),
      TagsCols.descriptionAr: _clean(p.descriptionAr),
      TagsCols.colorIndex: p.colorIndex.clamp(0, TagRules.colours - 1),
      TagsCols.departmentId: _clean(p.departmentId),
      TagsCols.subSpecialty: _clean(p.subSpecialty),
      TagsCols.kind: p.kind.value,
      TagsCols.defaultDays: p.kind == TagKind.temporary ? p.days : null,
      TagsCols.stage: p.kind == TagKind.stage ? 'lead' : null,
      TagsCols.exclusiveGroup: _clean(p.exclusiveGroup),
    };
    final String? id = p.id;
    if (id == null) {
      final String newId = RowStamper(identity: identity, clock: clock).newId();
      final DbRow? max = await tx.getOptional(TagsSql.maxSort);
      await tx.insert(Tables.tags, <String, Object?>{
        CommonCols.id: newId,
        TagsCols.key: TagRules.keyFor(name, newId),
        TagsCols.owner: TagOwner.clinic.value,
        TagsCols.sort: ((max?['s'] as num?)?.toInt() ?? 0) + 1,
        ...row,
      });
      return newId;
    }
    final DbRow? before = await tx.getOptional(TagsSql.byId, <Object?>[id]);
    if (before == null) {
      throw const NotFoundFailure();
    }
    if (TagModels.tag(before).isAutomatic) {
      throw const NotAllowedFailure();
    }
    await tx.update(Tables.tags, id, row);
    return id;
  });

  /// Archives a tag (it leaves the picker; people keep it) or brings it back.
  Future<void> setArchived(ArchiveTagParams p) => db.writeTransaction((DbTransaction tx) async {
    final DbRow? before = await tx.getOptional(TagsSql.byId, <Object?>[p.id]);
    if (before == null) {
      throw const NotFoundFailure();
    }
    if (TagModels.tag(before).isAutomatic) {
      throw const NotAllowedFailure();
    }
    await tx.update(Tables.tags, p.id, <String, Object?>{
      TagsCols.archivedAt: p.archived ? clock.now().toUtc().toIso8601String() : null,
    });
  });

  Future<List<TagSpecialty>> specialties() async {
    final List<DbRow> rows = await db.getAll(TagsSql.departments);
    return <TagSpecialty>[
      for (final DbRow r in rows)
        if (r['id'] is String && ((r['name'] as String?) ?? '').trim().isNotEmpty)
          TagSpecialty(
            id: r['id']! as String,
            name: (r['name']! as String).trim(),
            nameI18n: TagModels.i18n(r['name_i18n']),
          ),
    ];
  }
}
