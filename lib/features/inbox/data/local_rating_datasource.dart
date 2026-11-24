import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/cols/catalog_cols.dart';
import 'package:synapse/core/db/cols/common_cols.dart';
import 'package:synapse/core/db/cols/engine_cols.dart';
import 'package:synapse/core/db/cols/growth_cols.dart';
import 'package:synapse/core/db/cols/members_cols.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/inbox/data/inbox_models.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';
import 'package:synapse/features/inbox/domain/params/rating_params.dart';

/// A conversation's rating on this PC (specs/017 US8) and the two writes a device may make through `merge_row`:
/// a hand rating and "Looks right". The server turns them into a hand rating (source manual, kept in the history)
/// and recomputes the temperature. Throws; the repository maps errors.
class LocalRatingDatasource {
  const LocalRatingDatasource({required this.db, required this.clock});

  final AppDatabase db;
  final ClockService clock;

  static const String _id = CommonCols.id;
  static const String _del = CommonCols.deletedAt;

  static const String _one =
      'SELECT c.$_id AS id, c.${ConversationsCols.rating} AS rating, '
      'c.${ConversationsCols.ratingSource} AS rating_source, c.${ConversationsCols.ratingAt} AS rating_at, '
      'c.${ConversationsCols.aiScore} AS ai_score, c.${ConversationsCols.aiItemId} AS ai_item_id, '
      'c.${ConversationsCols.aiServiceKey} AS ai_service_key, c.${ConversationsCols.aiConcerns} AS ai_concerns, '
      'c.${ConversationsCols.aiReason} AS ai_reason, c.${ConversationsCols.aiConfidence} AS ai_confidence, '
      'c.${ConversationsCols.ratingChecked} AS rating_checked, c.${ConversationsCols.needsRating} AS needs_rating, '
      'ci.${CatalogItemsCols.name} AS item_name, m.${MembersCols.displayName} AS by_name, '
      '(SELECT s.${MessagingSettingsCols.rateNowUsed} || \'|\' || COALESCE(s.${MessagingSettingsCols.rateNowDay}, \'\') '
      'FROM ${Tables.messagingSettings} s WHERE s.$_del IS NULL LIMIT 1) AS rate_now '
      'FROM ${Tables.conversations} c '
      'LEFT JOIN ${Tables.catalogItems} ci ON ci.$_id = c.${ConversationsCols.aiItemId} '
      'LEFT JOIN ${Tables.members} m ON m.$_id = c.${CommonCols.updatedBy} '
      'WHERE c.$_id = ? AND c.$_del IS NULL';

  static const String _services =
      'SELECT $_id AS id, ${CatalogItemsCols.name} AS name FROM ${Tables.catalogItems} '
      "WHERE $_del IS NULL AND ${CatalogItemsCols.kind} = 'service' "
      'AND COALESCE(${CatalogItemsCols.isActive}, 1) = 1 ORDER BY ${CatalogItemsCols.name}';

  Stream<ConversationRating?> watch(String conversationId) => db
      .watch(_one, parameters: <Object?>[conversationId])
      .map((List<DbRow> rows) => rows.isEmpty ? null : _rating(rows.first));

  Stream<List<RatingServiceOption>> watchServices() => db
      .watch(_services)
      .map(
        (List<DbRow> rows) => <RatingServiceOption>[
          for (final DbRow r in rows)
            RatingServiceOption(id: r['id']! as String, name: (r['name'] as String?) ?? ''),
        ],
      );

  ConversationRating _rating(DbRow r) {
    final RatingSource? source = RatingSource.fromValue(r['rating_source'] as String?);
    final List<String> rateNow = ((r['rate_now'] as String?) ?? '').split('|');
    final DateTime today = clock.now().toLocal();
    final String day =
        '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    return ConversationRating(
      conversationId: r['id']! as String,
      grade: r['rating'] as String?,
      source: source,
      score: (r['ai_score'] as num?)?.toInt(),
      itemId: r['ai_item_id'] as String?,
      itemName: r['item_name'] as String?,
      serviceKey: r['ai_service_key'] as String?,
      concerns: (r['ai_concerns'] as num?)?.toInt() ?? 0,
      reason: r['ai_reason'] as String?,
      confidence: r['ai_confidence'] as String?,
      checked: _bool(r['rating_checked']),
      needsRating: _bool(r['needs_rating']),
      ratedAt: InboxModels.date(r['rating_at']),
      byName: source == RatingSource.manual ? r['by_name'] as String? : null,
      rateNowUsedToday: rateNow.length == 2 && rateNow[1] == day
          ? int.tryParse(rateNow[0]) ?? 0
          : 0,
    );
  }

  static bool _bool(Object? v) => v == 1 || v == true || v == '1';

  /// A hand rating, written like the server writes it so the card shows it at once; only rating, service,
  /// concerns and the note leave the PC (merge_row), and the server makes it a hand rating.
  Future<void> rateByHand(HandRatingParams p) => db.writeTransaction((DbTransaction tx) async {
    await tx.update(Tables.conversations, p.conversationId, <String, Object?>{
      ConversationsCols.rating: p.grade,
      ConversationsCols.aiItemId: p.itemId,
      ConversationsCols.aiServiceKey: p.itemId != null ? RatingServiceKey.item : p.serviceKey,
      ConversationsCols.aiConcerns: p.concerns,
      ConversationsCols.aiReason: p.note == null || p.note!.trim().isEmpty ? null : p.note!.trim(),
      ConversationsCols.ratingSource: RatingSource.manual.value,
      ConversationsCols.ratingAt: clock.now().toUtc().toIso8601String(),
      ConversationsCols.ratingChecked: 1,
      ConversationsCols.aiScore: null,
      ConversationsCols.aiConfidence: null,
      ConversationsCols.needsRating: 0,
    });
  });

  /// "Looks right" on a low-confidence rating.
  Future<void> markChecked(String conversationId) => db.writeTransaction((DbTransaction tx) async {
    await tx.update(Tables.conversations, conversationId, <String, Object?>{
      ConversationsCols.ratingChecked: 1,
    });
  });

  Future<bool> isOnline() async => (await db.watchConnection().first).connected;
}
