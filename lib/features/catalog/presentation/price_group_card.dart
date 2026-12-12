import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/presentation/manager/bulk_change_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/prices_setup_cubit.dart';

/// One specialty on the prices page: the unpriced count in the header, the group menu ("Set all
/// to…", "Raise / lower by %"), and one row per service with its price and "Exceptions (n)".
class PriceGroupCard extends StatelessWidget {
  const PriceGroupCard({
    required this.group,
    required this.currency,
    required this.exceptions,
    required this.onBulk,
    required this.onSave,
    required this.onExceptions,
    super.key,
  });

  final PriceGroup group;
  final CurrencyCode currency;
  final Map<String, int> exceptions;
  final void Function(BulkMode mode) onBulk;
  final void Function(ServiceEntity service, Money price) onSave;
  final void Function(ServiceEntity service) onExceptions;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final String id = group.department.id;
    return AppSection(
      key: ValueKey<String>('price_group_$id'),
      title: group.department.displayName(lang),
      description: CatalogStrings.servicesCount.counted(group.services.length),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              if (group.unpriced > 0)
                AppStatusChip(
                  key: ValueKey<String>('price_group_unpriced_$id'),
                  label: CatalogStrings.pricesUnpriced.tr(args: <String>['${group.unpriced}']),
                  tone: AppTone.warning,
                  icon: AppIcons.warning,
                ),
              AppButton(
                key: ValueKey<String>('price_group_set_all_$id'),
                label: CatalogStrings.bulkSetAll.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => onBulk(BulkMode.setAll),
              ),
              AppButton(
                key: ValueKey<String>('price_group_percent_$id'),
                label: CatalogStrings.bulkByPercent.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => onBulk(BulkMode.percent),
              ),
            ],
          ),
          for (final ServiceEntity s in group.services)
            _PriceRow(
              key: ValueKey<String>('price_row_${s.id}'),
              service: s,
              currency: currency,
              exceptions: exceptions[s.id] ?? 0,
              onSave: (Money m) => onSave(s, m),
              onExceptions: () => onExceptions(s),
            ),
        ],
      ),
    );
  }
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.service,
    required this.currency,
    required this.exceptions,
    required this.onSave,
    required this.onExceptions,
    super.key,
  });

  final ServiceEntity service;
  final CurrencyCode currency;
  final int exceptions;
  final ValueChanged<Money> onSave;
  final VoidCallback onExceptions;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool unpriced = service.needsPrice;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s12,
        vertical: AppSizes.s4,
      ),
      decoration: BoxDecoration(
        color: unpriced ? c.warningSoft : AppColors.transparent,
        borderRadius: BorderRadius.circular(AppSizes.rMd),
      ),
      child: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          Expanded(
            child: Text(
              service.displayName(context.locale.languageCode),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.type.body.copyWith(color: c.textPrimary),
            ),
          ),
          SizedBox(
            width: 160,
            child: AppMoneyField(
              // Keyed by the price, so a bulk change shows the new price in the field.
              key: ValueKey<String>('price_field_${service.id}_${service.clinicPrice?.minor}'),
              currency: currency,
              initial: service.clinicPrice,
              onSubmitted: (Money? m) {
                if (m != null) {
                  onSave(m);
                }
              },
            ),
          ),
          AppButton(
            key: ValueKey<String>('price_exceptions_${service.id}'),
            label: CatalogStrings.pricesExceptions.tr(args: <String>['$exceptions']),
            variant: exceptions > 0 ? AppButtonVariant.soft : AppButtonVariant.ghost,
            onPressed: onExceptions,
          ),
        ],
      ),
    );
  }
}
