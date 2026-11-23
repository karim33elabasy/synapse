import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/features/catalog/domain/entities/price_change_entity.dart';

/// A row of the price history, with the name of the member who made the change.
abstract class PriceChangeModel {
  static const String historySql =
      '''
SELECT pc.id AS id, pc.item_id AS item_id, pc.scope AS scope, pc.old_minor AS old_minor,
  pc.new_minor AS new_minor, pc.currency AS currency, pc.bulk_id AS bulk_id, pc.note AS note,
  pc.changed_at AS changed_at, (CASE WHEN COALESCE(m.is_system, 0) = 1 THEN '${SystemMember.nameMarker}' ELSE m.display_name END) AS changed_by
FROM price_changes pc
LEFT JOIN members m ON m.id = pc.updated_by
WHERE pc.item_id = ?
ORDER BY pc.changed_at DESC
''';

  static PriceChangeEntity fromRow(DbRow r) {
    final CurrencyCode currency = CurrencyCode.of((r['currency'] as String?) ?? 'EGP');
    return PriceChangeEntity(
      id: r['id']! as String,
      itemId: r['item_id']! as String,
      scope: PriceScope.fromValue(r['scope'] as String?),
      oldPrice: PriceChangeEntity.money(r['old_minor'] as int?, currency),
      newPrice: PriceChangeEntity.money(r['new_minor'] as int?, currency),
      bulkId: r['bulk_id'] as String?,
      note: r['note'] as String?,
      changedAt:
          DateTime.tryParse((r['changed_at'] as String?) ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      changedByName: r['changed_by'] as String?,
    );
  }
}
