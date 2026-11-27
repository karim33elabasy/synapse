import 'dart:async';
import 'dart:convert';

import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/automation/data/templates_sql.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/params/template_params.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';
import 'package:synapse/features/automation/domain/rules/gendered_words.dart';

/// Rows of `message_templates` as entities.
abstract final class TemplateModels {
  static DateTime? date(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

  static String? _text(Object? v) => v is String && v.trim().isNotEmpty ? v : null;

  static Object? _json(Object? v) {
    if (v is! String || v.isEmpty) {
      return null;
    }
    try {
      return jsonDecode(v);
    } on FormatException {
      return null;
    }
  }

  static List<TemplateButton> buttons(Object? v) {
    final Object? d = _json(v);
    return <TemplateButton>[
      if (d is List)
        for (final Object? b in d)
          if (b is Map)
            TemplateButton.fromJson(<String, Object?>{
              for (final MapEntry<dynamic, dynamic> e in b.entries) '${e.key}': e.value,
            }),
    ];
  }

  static Map<String, String> fallbacks(Object? v) {
    final Object? d = _json(v);
    return <String, String>{
      if (d is Map)
        for (final MapEntry<dynamic, dynamic> e in d.entries)
          if (e.value is String && (e.value as String).trim().isNotEmpty)
            '${e.key}': e.value as String,
    };
  }

  static MessageTemplateEntity template(DbRow r) => MessageTemplateEntity(
    id: r[CommonCols.id]! as String,
    key: (r[MessageTemplatesCols.key] as String?) ?? '',
    version: (r[MessageTemplatesCols.version] as num?)?.toInt() ?? 1,
    kind: TemplateKind.fromCode(r[MessageTemplatesCols.kind]),
    category: TemplateCategory.fromCode(r[MessageTemplatesCols.category]),
    language: (r[MessageTemplatesCols.language] as String?) ?? 'ar',
    nameEn: _text(r[MessageTemplatesCols.nameEn]),
    nameAr: _text(r[MessageTemplatesCols.nameAr]),
    descriptionEn: _text(r[MessageTemplatesCols.descriptionEn]),
    descriptionAr: _text(r[MessageTemplatesCols.descriptionAr]),
    headerText: _text(r[MessageTemplatesCols.headerText]),
    body: (r[MessageTemplatesCols.body] as String?) ?? '',
    footer: _text(r[MessageTemplatesCols.footer]),
    buttons: buttons(r[MessageTemplatesCols.buttons]),
    variableFallbacks: fallbacks(r[MessageTemplatesCols.variableFallbacks]),
    departmentId: _text(r[MessageTemplatesCols.departmentId]),
    subSpecialty: _text(r[MessageTemplatesCols.subSpecialty]),
    status: TemplateStatus.fromCode(r[MessageTemplatesCols.status]),
    statusReason: _text(r[MessageTemplatesCols.statusReason]),
    statusAt: date(r[MessageTemplatesCols.statusAt]),
    quality: _text(r[MessageTemplatesCols.quality]),
    metaTemplateId: _text(r[MessageTemplatesCols.metaTemplateId]),
    replacesId: _text(r[MessageTemplatesCols.replacesId]),
    submittedAt: date(r[MessageTemplatesCols.submittedAt]),
    usedByFlows: (r['used_by'] as num?)?.toInt() ?? 0,
  );

  /// One row per key: the version being sent (the latest approved, else the latest), with a later version that is
  /// still a draft, under review or rejected attached as [MessageTemplateEntity.newerVersion].
  static List<MessageTemplateEntity> grouped(List<MessageTemplateEntity> rows) {
    final Map<String, List<MessageTemplateEntity>> byKey = <String, List<MessageTemplateEntity>>{};
    for (final MessageTemplateEntity t in rows) {
      byKey.putIfAbsent('${t.key}|${t.language}', () => <MessageTemplateEntity>[]).add(t);
    }
    final List<MessageTemplateEntity> out = <MessageTemplateEntity>[];
    for (final List<MessageTemplateEntity> versions in byKey.values) {
      versions.sort(
        (MessageTemplateEntity a, MessageTemplateEntity b) => b.version.compareTo(a.version),
      );
      final MessageTemplateEntity latest = versions.first;
      final MessageTemplateEntity live = versions.firstWhere(
        (MessageTemplateEntity t) => t.status == TemplateStatus.approved,
        orElse: () => latest,
      );
      out.add(identical(live, latest) ? latest : live.withNewer(latest));
    }
    return out;
  }
}

/// The clinic's messages on this PC. Writes upload through `merge_row` (`automation.manage`); Meta's states are
/// written by the server and arrive by sync.
class LocalTemplatesDatasource {
  const LocalTemplatesDatasource({required this.db, required this.identity, required this.clock});

  final AppDatabase db;
  final CurrentIdentity identity;
  final ClockService clock;

  Stream<List<MessageTemplateEntity>> watchTemplates() => db
      .watch(TemplatesSql.all)
      .map(
        (List<DbRow> rows) => TemplateModels.grouped(<MessageTemplateEntity>[
          for (final DbRow r in rows) TemplateModels.template(r),
        ]),
      );

  /// The country, prices and connection (re-read when the clinic's rows change) joined with the PC's connection.
  Stream<TemplatesContext> watchContext() {
    late final StreamController<TemplatesContext> out;
    TemplatesContext? data;
    bool online = false;
    final List<StreamSubscription<Object?>> subs = <StreamSubscription<Object?>>[];
    void push() {
      final TemplatesContext? d = data;
      if (d != null && !out.isClosed) {
        out.add(
          TemplatesContext(
            country: d.country,
            pricesUsdMicro: d.pricesUsdMicro,
            connected: d.connected,
            online: online,
          ),
        );
      }
    }

    out = StreamController<TemplatesContext>(
      onListen: () {
        subs
          ..add(
            db.watch(TemplatesSql.connection).asyncMap((_) => _context()).listen((
              TemplatesContext c,
            ) {
              data = c;
              push();
            }, onError: out.addError),
          )
          ..add(
            db.watchConnection().listen((ConnectionStatus s) {
              online = s.connected;
              push();
            }, onError: out.addError),
          );
      },
      onCancel: () async {
        for (final StreamSubscription<Object?> s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }

  Future<TemplatesContext> _context() async {
    final DbRow? org = await db.getOptional(TemplatesSql.organization);
    final Object? settings = TemplateModels._json(org?['settings']);
    final String country =
        settings is Map &&
            settings['country'] is String &&
            (settings['country'] as String).isNotEmpty
        ? (settings['country'] as String).toUpperCase()
        : 'EG';
    final String today = clock.now().toUtc().toIso8601String().substring(0, 10);
    final Map<String, int> prices = <String, int>{};
    for (final DbRow r in await db.getAll(TemplatesSql.prices, <Object?>[country])) {
      final String? cat = r['category'] as String?;
      final String from = (r['valid_from'] as String?) ?? '';
      if (cat != null && !prices.containsKey(cat) && from.compareTo(today) <= 0) {
        prices[cat] = (r['usd_micro'] as num?)?.toInt() ?? 0;
      }
    }
    final DbRow? conn = await db.getOptional(TemplatesSql.connection);
    return TemplatesContext(
      country: country,
      pricesUsdMicro: prices,
      connected: conn?['status'] == 'connected',
    );
  }

  static String? _clean(String? v) {
    final String t = (v ?? '').trim();
    return t.isEmpty ? null : t;
  }

  Map<String, Object?> _row(SaveTemplateParams p) {
    final bool session = p.kind == TemplateKind.session;
    final List<String> used = TemplateRules.variablesOf(
      header: p.headerText,
      body: p.body,
      footer: p.footer,
    );
    return <String, Object?>{
      MessageTemplatesCols.kind: p.kind.code,
      MessageTemplatesCols.category: session ? null : p.category?.code,
      MessageTemplatesCols.language: p.language,
      MessageTemplatesCols.nameEn: _clean(p.nameEn),
      MessageTemplatesCols.nameAr: _clean(p.nameAr),
      MessageTemplatesCols.descriptionEn: _clean(p.descriptionEn),
      MessageTemplatesCols.descriptionAr: _clean(p.descriptionAr),
      MessageTemplatesCols.headerText: _clean(p.headerText),
      MessageTemplatesCols.body: p.body.trim(),
      MessageTemplatesCols.footer: _clean(p.footer),
      MessageTemplatesCols.buttons: jsonEncode(<Map<String, Object?>>[
        for (final TemplateButton b in p.buttons) b.toJson(),
      ]),
      MessageTemplatesCols.variableFallbacks: jsonEncode(<String, String>{
        for (final MapEntry<String, String> e in p.variableFallbacks.entries)
          if (used.contains(e.key) && e.value.trim().isNotEmpty)
            e.key: e.value.trim().substring(
              0,
              e.value.trim().length.clamp(0, TemplateRules.fallbackMax),
            ),
      }),
      MessageTemplatesCols.departmentId: _clean(p.departmentId),
      MessageTemplatesCols.subSpecialty: _clean(p.subSpecialty),
    };
  }

  /// A new message (a draft; a conversation message is ready at once), a change in place, or the next version of
  /// an approved template (research R2). Returns the written row's id.
  Future<String> save(SaveTemplateParams p) => db.writeTransaction((DbTransaction tx) async {
    final Map<String, Object?> row = _row(p);
    final String? id = p.id;
    final RowStamper stamper = RowStamper(identity: identity, clock: clock);
    if (id == null) {
      final String newId = stamper.newId();
      await tx.insert(Tables.messageTemplates, <String, Object?>{
        CommonCols.id: newId,
        MessageTemplatesCols.key: TemplateRules.keyFor(
          p.nameEn.trim().isEmpty ? p.nameAr : p.nameEn,
          newId,
        ),
        MessageTemplatesCols.version: 1,
        MessageTemplatesCols.status: p.kind == TemplateKind.session
            ? TemplateStatus.approved.code
            : TemplateStatus.draft.code,
        ...row,
      });
      return newId;
    }
    final DbRow? before = await tx.getOptional(TemplatesSql.byId, <Object?>[id]);
    if (before == null) {
      throw const NotFoundFailure();
    }
    final MessageTemplateEntity t = TemplateModels.template(before);
    switch (TemplateRules.editMode(t)) {
      case TemplateEditMode.locked:
        throw const NotAllowedFailure();
      case TemplateEditMode.inPlace:
        // The kind and the key never change; a session message keeps its own status.
        row.remove(MessageTemplatesCols.kind);
        await tx.update(Tables.messageTemplates, id, row);
        return id;
      case TemplateEditMode.newVersion:
        if (await tx.getOptional(TemplatesSql.pendingVersion, <Object?>[t.key, t.version]) !=
            null) {
          throw const NotAllowedFailure();
        }
        final DbRow? max = await tx.getOptional(TemplatesSql.maxVersion, <Object?>[t.key]);
        final String newId = stamper.newId();
        await tx.insert(Tables.messageTemplates, <String, Object?>{
          CommonCols.id: newId,
          MessageTemplatesCols.key: t.key,
          MessageTemplatesCols.version: ((max?['v'] as num?)?.toInt() ?? t.version) + 1,
          MessageTemplatesCols.status: TemplateStatus.draft.code,
          MessageTemplatesCols.replacesId: t.id,
          ...row,
          MessageTemplatesCols.kind: t.kind.code,
          MessageTemplatesCols.language: t.language,
        });
        return newId;
    }
  });

  /// Removes a message here (a draft never sent to Meta, or a conversation message).
  Future<void> deleteLocal(String id) => db.writeTransaction((DbTransaction tx) async {
    if (await tx.getOptional(TemplatesSql.byId, <Object?>[id]) == null) {
      return;
    }
    await tx.update(Tables.messageTemplates, id, <String, Object?>{
      CommonCols.deletedAt: clock.now().toUtc().toIso8601String(),
    });
  });

  /// The variables a person's message can fill on this PC: names, the clinic and the branch.
  Future<Map<String, String>> valuesFor(String? contactId) async {
    final DbRow? c = contactId == null
        ? null
        : await db.getOptional(TemplatesSql.contact, <Object?>[contactId]);
    final DbRow? org = await db.getOptional(TemplatesSql.organization);
    final DbRow? b = await db.getOptional(TemplatesSql.branch, <Object?>[c?['branch_id']]);
    final String name = ((c?['full_name'] as String?) ?? '').trim();
    final String first = name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
    final String? gender = c?['gender'] as String?;
    return <String, String>{
      if (name.isNotEmpty) 'patient_name': name,
      if (name.isNotEmpty) 'first_name': first,
      if (c != null) 'salutation': GenderedWords.salutation(gender: gender, firstName: first),
      if (c != null) 'please': GenderedWords.please(gender: gender),
      if (_clean(org?['name'] as String?) != null) 'clinic_name': (org!['name']! as String).trim(),
      if (_clean(b?['phone'] as String?) != null) 'clinic_phone': (b!['phone']! as String).trim(),
      if (_clean(b?['name'] as String?) != null) 'branch_name': (b!['name']! as String).trim(),
    };
  }
}
