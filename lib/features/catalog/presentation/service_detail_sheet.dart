import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' as intl;
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/features/catalog/domain/entities/price_change_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/presentation/manager/service_detail_cubit.dart';

/// One service: its clinic price (changed in place by the owner) and its price history.
Future<void> showServiceDetailSheet(
  BuildContext context, {
  required ServiceEntity service,
  required bool canManage,
  required ServiceDetailCubit Function(String itemId) createCubit,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<ServiceDetailCubit>(
        create: (_) => createCubit(service.id)..watch(),
        child: _DetailBody(
          service: service,
          canManage: canManage,
          onClose: () => Navigator.of(sheet).pop(),
        ),
      );
    },
  );
}

class _DetailBody extends StatefulWidget {
  const _DetailBody({required this.service, required this.canManage, required this.onClose});

  final ServiceEntity service;
  final bool canManage;
  final VoidCallback onClose;

  @override
  State<_DetailBody> createState() => _DetailBodyState();
}

class _DetailBodyState extends State<_DetailBody> {
  bool _editing = false;
  Money? _typed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final ServiceEntity s = widget.service;
    return BlocBuilder<ServiceDetailCubit, ServiceDetailState>(
      builder: (BuildContext context, ServiceDetailState state) {
        return AppSideSheet(
          title: s.displayName(lang),
          closeTooltip: CommonStrings.back.tr(),
          onCloseRequested: widget.onClose,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              Text(
                '${s.departmentName ?? ''} · ${CatalogStrings.minutes.tr(args: <String>['${s.durationMin}'])}',
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
              Row(
                children: <Widget>[
                  Text(
                    CatalogStrings.detailPrice.tr(),
                    style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                  const SizedBox(width: AppSizes.s12),
                  if (s.clinicPrice != null)
                    AppMoney(s.clinicPrice!)
                  else
                    AppStatusChip(label: CatalogStrings.priceNeeds.tr(), tone: AppTone.warning),
                ],
              ),
              if (widget.canManage && !_editing)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: const ValueKey<String>('detail_edit'),
                    label: CatalogStrings.detailEdit.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => setState(() => _editing = true),
                  ),
                ),
              if (widget.canManage && _editing) ...<Widget>[
                if (state.currency != null)
                  AppMoneyField(
                    key: const ValueKey<String>('detail_price'),
                    currency: state.currency!,
                    initial: s.clinicPrice,
                    onSubmitted: (Money? m) => _typed = m,
                    autofocus: true,
                  ),
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: AppButton(
                    key: const ValueKey<String>('detail_save'),
                    label: CatalogStrings.detailEdit.tr(),
                    isLoading: state.busy,
                    onPressed: state.busy || state.currency == null || _typed == null
                        ? null
                        : () async {
                            final bool ok = await context.read<ServiceDetailCubit>().setPrice(
                              _typed,
                            );
                            if (ok && mounted) {
                              setState(() => _editing = false);
                            }
                          },
                  ),
                ),
              ],
              if (widget.canManage)
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: const ValueKey<String>('detail_active'),
                    label: (s.isActive ? CatalogStrings.turnOff : CatalogStrings.turnOn).tr(),
                    variant: AppButtonVariant.secondary,
                    isLoading: state.busy,
                    onPressed: state.busy
                        ? null
                        : () async {
                            final ServiceDetailCubit cubit = context.read<ServiceDetailCubit>();
                            await cubit.setActive(active: !s.isActive);
                            if (mounted && cubit.state.failure == null) {
                              widget.onClose();
                            }
                          },
                  ),
                ),
              Text(
                CatalogStrings.detailHistory.tr(),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
              if (state.history.isEmpty && state.loaded)
                Text(
                  CatalogStrings.detailNoHistory.tr(),
                  style: context.type.body.copyWith(color: c.textMuted),
                )
              else
                for (final PriceChangeEntity h in state.history) _HistoryRow(change: h),
            ],
          ),
        );
      },
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.change});

  final PriceChangeEntity change;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String when = intl.DateFormat.yMMMd(
      context.locale.toString(),
    ).add_jm().format(change.changedAt.toLocal());
    final String who = (change.changedByName ?? '').trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (change.oldPrice != null)
              AppMoney(change.oldPrice!)
            else
              Text(AppFormat.emptyValue, style: context.type.body),
            const SizedBox(width: AppSizes.s8),
            Icon(AppIcons.next(context), size: 16, color: c.textMuted),
            const SizedBox(width: AppSizes.s8),
            if (change.newPrice != null)
              AppMoney(change.newPrice!)
            else
              Text(AppFormat.emptyValue, style: context.type.body),
          ],
        ),
        Text(
          (who.isEmpty ? '' : CatalogStrings.detailBy.tr(args: <String>[who, when])).trim().isEmpty
              ? when
              : CatalogStrings.detailBy.tr(args: <String>[who, when]),
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
        if (change.note != null)
          Text(change.note!, style: context.type.caption.copyWith(color: c.textSecondary)),
        const SizedBox(height: AppSizes.s8),
      ],
    );
  }
}
