import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/rules/bulk_plan.dart';
import 'package:synapse/features/catalog/presentation/manager/bulk_change_cubit.dart';

/// Opens the bulk change beside the list: "Raise / lower by %" or, with the clinic [currency],
/// "Set all to…"; then round, note it, preview old → new, apply.
Future<void> showBulkChangeSheet(
  BuildContext context, {
  required BulkChangeCubit Function() createCubit,
  CurrencyCode? currency,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<BulkChangeCubit>(
        create: (_) => createCubit(),
        child: BlocConsumer<BulkChangeCubit, BulkChangeState>(
          listener: (BuildContext context, BulkChangeState state) {
            if (state.appliedCount != null) {
              Navigator.of(sheet).pop();
              AppToast.show(
                context,
                message: CatalogStrings.bulkDone.counted(state.appliedCount ?? 0),
                tone: AppTone.success,
              );
            }
          },
          builder: (BuildContext context, BulkChangeState state) =>
              _BulkBody(state: state, currency: currency, onClose: () => Navigator.of(sheet).pop()),
        ),
      );
    },
  );
}

class _BulkBody extends StatelessWidget {
  const _BulkBody({required this.state, required this.currency, required this.onClose});

  final BulkChangeState state;
  final CurrencyCode? currency;
  final VoidCallback onClose;

  static String _roundLabel(RoundingStep s) => switch (s) {
    RoundingStep.none => CatalogStrings.roundNone,
    RoundingStep.one => CatalogStrings.roundOne,
    RoundingStep.five => CatalogStrings.roundFive,
    RoundingStep.ten => CatalogStrings.roundTen,
    RoundingStep.fifty => CatalogStrings.roundFifty,
  };

  @override
  Widget build(BuildContext context) {
    final BulkChangeCubit cubit = context.read<BulkChangeCubit>();
    final bool setAll = state.mode == BulkMode.setAll && currency != null;
    return AppSideSheet(
      title: CatalogStrings.bulkTitle.tr(),
      closeTooltip: CommonStrings.back.tr(),
      onCloseRequested: onClose,
      footer: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: AppButton(
          key: const ValueKey<String>('bulk_apply'),
          label: CatalogStrings.bulkApply.counted(state.applying),
          isLoading: state.busy,
          onPressed: state.applying == 0 || state.busy ? null : cubit.apply,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          if (currency != null)
            AppSegmented<BulkMode>(
              key: const ValueKey<String>('bulk_mode'),
              value: state.mode,
              onChanged: cubit.setMode,
              segments: <AppSegment<BulkMode>>[
                AppSegment<BulkMode>(value: BulkMode.setAll, label: CatalogStrings.bulkSetAll.tr()),
                AppSegment<BulkMode>(
                  value: BulkMode.percent,
                  label: CatalogStrings.bulkByPercent.tr(),
                ),
              ],
            ),
          if (setAll)
            AppMoneyField(
              key: const ValueKey<String>('bulk_set_all_price'),
              currency: currency!,
              label: CatalogStrings.bulkNewPrice.tr(),
              help: CatalogStrings.infoBulkSetAll.tr(),
              onChanged: cubit.setPrice,
              onSubmitted: cubit.setPrice,
              autofocus: true,
            )
          else ...<Widget>[
            AppSegmented<bool>(
              key: const ValueKey<String>('bulk_direction'),
              value: state.raise,
              onChanged: cubit.setRaise,
              segments: <AppSegment<bool>>[
                AppSegment<bool>(value: true, label: CatalogStrings.bulkRaise.tr()),
                AppSegment<bool>(value: false, label: CatalogStrings.bulkLower.tr()),
              ],
            ),
            AppTextField(
              key: const ValueKey<String>('bulk_percent'),
              label: CatalogStrings.bulkPercent.tr(),
              help: CatalogStrings.infoBulkPercent.tr(),
              description: CatalogStrings.descBulkPercent.tr(),
              kind: AppTextFieldKind.number,
              ltr: true,
              onChanged: cubit.setPercentText,
            ),
          ],
          if (state.failure != null)
            AppStatusChip(
              label: state.failure!.messageKey.tr(),
              tone: AppTone.danger,
              icon: AppIcons.error,
            ),
          AppSegmented<RoundingStep>(
            key: const ValueKey<String>('bulk_rounding'),
            label: CatalogStrings.bulkRounding.tr(),
            help: CatalogStrings.infoBulkRounding.tr(),
            description: CatalogStrings.descBulkRounding.tr(),
            value: state.step,
            onChanged: cubit.setStep,
            segments: <AppSegment<RoundingStep>>[
              for (final RoundingStep s in RoundingStep.values)
                AppSegment<RoundingStep>(value: s, label: _roundLabel(s).tr()),
            ],
          ),
          AppTextField(
            key: const ValueKey<String>('bulk_note'),
            label: CatalogStrings.bulkNote.tr(),
            help: CatalogStrings.infoBulkNote.tr(),
            description: CatalogStrings.descBulkNote.tr(),
            onChanged: cubit.setNote,
          ),
          if (state.rows.isNotEmpty) _Preview(rows: state.rows),
        ],
      ),
    );
  }
}

/// The old → new table shown before anything is saved.
class _Preview extends StatelessWidget {
  const _Preview({required this.rows});

  final List<BulkRow> rows;

  static String _skipLabel(BulkSkip s) => switch (s) {
    BulkSkip.zero => CatalogStrings.bulkSkipZero,
    BulkSkip.same => CatalogStrings.bulkSkipSame,
    BulkSkip.unpriced || BulkSkip.none => CatalogStrings.bulkSkipUnpriced,
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return Column(
      key: const ValueKey<String>('bulk_preview'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(
          CatalogStrings.bulkPreview.tr(),
          style: context.type.bodyStrong.copyWith(color: c.textPrimary),
        ),
        for (final BulkRow r in rows)
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  r.service.displayName(lang),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.body.copyWith(color: c.textPrimary),
                ),
              ),
              if (r.oldPrice != null)
                AppMoney(r.oldPrice!)
              else
                Text(
                  CatalogStrings.priceNeeds.tr(),
                  style: context.type.caption.copyWith(color: c.warning),
                ),
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s8),
                child: Icon(AppIcons.next(context), size: AppSizes.s16, color: c.textMuted),
              ),
              if (r.applies)
                AppMoney(r.newPrice!)
              else
                AppStatusChip(label: _skipLabel(r.skip).tr(), tone: AppTone.neutral),
            ],
          ),
      ],
    );
  }
}
