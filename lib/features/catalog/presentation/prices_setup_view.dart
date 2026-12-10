import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/presentation/bulk_change_sheet.dart';
import 'package:synapse/features/catalog/presentation/manager/bulk_change_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/price_exceptions_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/prices_setup_cubit.dart';
import 'package:synapse/features/catalog/presentation/price_exceptions_sheet.dart';
import 'package:synapse/features/catalog/presentation/price_group_card.dart';

/// "How much does each service cost?" (specs/012 T044): one group per specialty with the unpriced
/// services highlighted and counted, the group menu for bulk changes, and "Exceptions (n)" on each
/// row. It does not scroll by itself: the page that holds it scrolls.
class PricesSetupView extends StatelessWidget {
  const PricesSetupView({
    required this.createBulkCubit,
    required this.createExceptionsCubit,
    this.reviewMode = false,
    super.key,
  });

  /// A bulk change cubit, its rounding already at the clinic's money rule.
  final BulkChangeCubit Function(BulkMode mode) createBulkCubit;
  final PriceExceptionsCubit Function(String itemId) createExceptionsCubit;

  /// The guide was finished: the summary says what is set rather than what is left.
  final bool reviewMode;

  Future<void> _save(BuildContext context, ServiceEntity s, Money price) async {
    final Failure? f = await context.read<PricesSetupCubit>().save(s, price);
    if (!context.mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f == null ? CatalogStrings.priceSaved.tr() : f.messageKey.tr(),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocBuilder<PricesSetupCubit, PricesSetupState>(
      builder: (BuildContext context, PricesSetupState state) {
        final CurrencyCode? currency = state.currency;
        if (!state.loaded || currency == null) {
          return state.failure == null
              ? const AppSkeleton(rows: 4)
              : AppErrorState(
                  message: state.failure!.messageKey.tr(),
                  retryLabel: CatalogStrings.tryAgain.tr(),
                  onRetry: context.read<PricesSetupCubit>().watch,
                );
        }
        final List<PriceGroup> groups = state.groups;
        if (groups.isEmpty) {
          return AppEmptyState(
            icon: AppIcons.money,
            title: CatalogStrings.pricesEmptyTitle.tr(),
            body: CatalogStrings.pricesEmptyBody.tr(),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                AppStatusChip(
                  key: const ValueKey<String>('prices_summary'),
                  label: state.unpriced == 0
                      ? CatalogStrings.pricesAllSet.counted(state.services.length)
                      : CatalogStrings.priceEntryRemaining.tr(args: <String>['${state.unpriced}']),
                  tone: state.unpriced == 0 ? AppTone.success : AppTone.warning,
                  icon: state.unpriced == 0 ? AppIcons.checkCircle : AppIcons.warning,
                ),
                if (!reviewMode || state.unpriced > 0)
                  Text(
                    CatalogStrings.pricePlaceholder.tr(),
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
              ],
            ),
            for (final PriceGroup g in groups)
              PriceGroupCard(
                group: g,
                currency: currency,
                exceptions: state.exceptions,
                onSave: (ServiceEntity s, Money price) => _save(context, s, price),
                onBulk: (BulkMode mode) => showBulkChangeSheet(
                  context,
                  currency: currency,
                  createCubit: () => createBulkCubit(mode)..setServices(g.services),
                ),
                onExceptions: (ServiceEntity s) => showPriceExceptionsSheet(
                  context,
                  service: s,
                  createCubit: () => createExceptionsCubit(s.id),
                ),
              ),
          ],
        );
      },
    );
  }
}
