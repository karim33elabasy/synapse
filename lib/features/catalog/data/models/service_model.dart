import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/data/models/department_model.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';

/// A service row joined with its department, read in the clinic's currency.
abstract class ServiceModel {
  static ServiceEntity fromRow(DbRow r) {
    final int? minor = r['default_price_minor'] as int?;
    final CurrencyCode currency = CurrencyCode.of((r['currency'] as String?) ?? 'EGP');
    return ServiceEntity(
      id: r['id']! as String,
      departmentId: r['department_id']! as String,
      serviceType: ServiceType.fromValue(r['service_type'] as String?),
      name: (r['name'] as String?) ?? '',
      nameI18n: DepartmentModel.decodeNames(r['name_i18n'] as String?),
      code: r['code'] as String?,
      durationMin: (r['duration_min'] as int?) ?? 0,
      slots: (r['slots'] as num?)?.toInt(),
      clinicPrice: minor == null ? null : Money(minor, currency),
      isActive: ((r['is_active'] as int?) ?? 1) == 1,
      presetKey: r['preset_key'] as String?,
      departmentName: r['department_name'] as String?,
      departmentColorIndex: (r['department_color'] as int?) ?? 0,
      costKind: (r['cost_kind'] as String?) ?? 'none',
      costValue: (r['cost_value'] as num?)?.toInt() ?? 0,
      shownOnline: ((r['shown_online'] as num?)?.toInt() ?? 1) == 1,
    );
  }
}
