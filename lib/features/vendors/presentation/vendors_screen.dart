import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/presentation/manager/vendors_cubit.dart';
import 'package:synapse/features/vendors/presentation/vendor_form_sheet.dart';
import 'package:synapse/features/vendors/presentation/vendor_words.dart';

/// Vendors and labs: what the clinic owes in one figure, then every outside party with its balance (those
/// the clinic owes first). Needs a [VendorsCubit] above it.
class VendorsScreen extends StatefulWidget {
  const VendorsScreen({
    required this.currency,
    required this.onOpen,
    this.canEdit = true,
    this.onBack,
    super.key,
  });

  /// The clinic's currency code (`EGP`, `SAR`…).
  final String currency;

  /// Opens one vendor's statement.
  final void Function(BuildContext context, Vendor vendor) onOpen;

  /// The member may add and change cards (`expenses.record`).
  final bool canEdit;

  /// Back to the expenses screen.
  final VoidCallback? onBack;

  @override
  State<VendorsScreen> createState() => _VendorsScreenState();
}

class _VendorsScreenState extends State<VendorsScreen> {
  late final CurrencyCode _currency = CurrencyCode.of(widget.currency);
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add(BuildContext context) async {
    final VendorsCubit cubit = context.read<VendorsCubit>();
    final Vendor? saved = await openVendorForm(
      context,
      categories: cubit.state.categories,
      save: cubit.save,
      defaultCategoryFor: cubit.defaultCategoryFor,
      initialName: cubit.state.shown.isEmpty ? cubit.state.query.trim() : '',
    );
    if (saved != null && context.mounted) {
      widget.onOpen(context, saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final VendorsCubit cubit = context.read<VendorsCubit>();
    return BlocBuilder<VendorsCubit, VendorsState>(
      builder: (BuildContext context, VendorsState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppPageHeader(
            title: VendorStrings.title.tr(),
            help: VendorStrings.help.tr(),
            leading: widget.onBack == null
                ? null
                : AppButton(
                    key: const ValueKey<String>('vendors_back'),
                    label: VendorStrings.back.tr(),
                    icon: AppIcons.back(context),
                    variant: AppButtonVariant.ghost,
                    onPressed: widget.onBack,
                  ),
            primaryAction: widget.canEdit
                ? AppButton(
                    key: const ValueKey<String>('vendors_add'),
                    label: VendorStrings.add.tr(),
                    icon: AppIcons.add,
                    onPressed: () => unawaited(_add(context)),
                  )
                : null,
          ),
          if (s.vendors.isNotEmpty) ...<Widget>[
            _kpis(context, s),
            const SizedBox(height: AppSizes.s16),
            _filters(context, s, cubit),
            const SizedBox(height: AppSizes.s16),
          ],
          Expanded(child: _list(context, s, cubit)),
        ],
      ),
    );
  }

  Widget _kpis(BuildContext context, VendorsState s) => Wrap(
    spacing: AppSizes.s12,
    runSpacing: AppSizes.s12,
    children: <Widget>[
      SizedBox(
        width: 260,
        child: AppKpiTile(
          key: const ValueKey<String>('vendors_kpi_owed'),
          label: VendorStrings.kpiOwed.tr(),
          value: ExpenseLabels.money(s.owedMinor, _currency),
          help: VendorStrings.kpiOwedHelp.tr(),
        ),
      ),
      SizedBox(
        width: 220,
        child: AppKpiTile(
          key: const ValueKey<String>('vendors_kpi_count'),
          label: VendorStrings.kpiCount.tr(),
          value: '${s.owingCount}',
          help: VendorStrings.kpiCountHelp.tr(),
        ),
      ),
      if (s.aheadMinor > 0)
        SizedBox(
          width: 220,
          child: AppKpiTile(
            key: const ValueKey<String>('vendors_kpi_ahead'),
            label: VendorStrings.kpiAhead.tr(),
            value: ExpenseLabels.money(s.aheadMinor, _currency),
            help: VendorStrings.kpiAheadHelp.tr(),
          ),
        ),
    ],
  );

  Widget _filters(BuildContext context, VendorsState s, VendorsCubit cubit) => Wrap(
    spacing: AppSizes.s8,
    runSpacing: AppSizes.s8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: <Widget>[
      SizedBox(
        width: 280,
        child: AppTextField(
          key: const ValueKey<String>('vendors_search'),
          controller: _search,
          placeholder: VendorStrings.search.tr(),
          help: VendorStrings.searchHelp.tr(),
          prefixIcon: AppIcons.search,
          onChanged: cubit.setQuery,
        ),
      ),
      AppChip(
        key: const ValueKey<String>('vendors_kind_all'),
        label: VendorStrings.kindAll.tr(),
        selected: s.kind == null,
        onPressed: () => cubit.setKind(null),
      ),
      for (final VendorKind k in VendorKind.values)
        if (s.vendors.any((Vendor v) => v.kind == k))
          AppChip(
            key: ValueKey<String>('vendors_kind_${k.wire}'),
            label: VendorWords.kind(k),
            selected: s.kind == k,
            onPressed: () => cubit.setKind(s.kind == k ? null : k),
          ),
      AppChip(
        key: const ValueKey<String>('vendors_owing'),
        label: VendorStrings.filterOwing.tr(),
        selected: s.owingOnly,
        icon: AppIcons.wallet,
        onPressed: () => cubit.setOwingOnly(!s.owingOnly),
      ),
    ],
  );

  Widget _list(BuildContext context, VendorsState s, VendorsCubit cubit) {
    if (!s.loaded) {
      return const AppSkeleton();
    }
    if (s.failure != null && s.vendors.isEmpty) {
      return AppErrorState(
        message: VendorStrings.failed.tr(),
        retryLabel: VendorStrings.retry.tr(),
        onRetry: cubit.retry,
      );
    }
    if (s.vendors.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.wallet,
        title: VendorStrings.emptyTitle.tr(),
        body: VendorStrings.emptyBody.tr(),
        action: widget.canEdit
            ? AppButton(
                label: VendorStrings.add.tr(),
                icon: AppIcons.add,
                variant: AppButtonVariant.secondary,
                onPressed: () => unawaited(_add(context)),
              )
            : null,
      );
    }
    final List<Vendor> shown = s.shown;
    if (shown.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.search,
        title: VendorStrings.emptyNoMatch.tr(),
        action: widget.canEdit && s.query.trim().isNotEmpty
            ? AppButton(
                label: VendorStrings.add.tr(),
                icon: AppIcons.add,
                variant: AppButtonVariant.secondary,
                onPressed: () => unawaited(_add(context)),
              )
            : null,
      );
    }
    final AppColors c = context.colors;
    return AppCard(
      padding: EdgeInsets.zero,
      child: ListView.separated(
        itemCount: shown.length,
        separatorBuilder: (BuildContext _, int _) => Divider(height: 1, color: c.border),
        itemBuilder: (BuildContext context, int i) {
          final Vendor v = shown[i];
          return _VendorRow(
            key: ValueKey<String>('vendor_${v.id}'),
            vendor: v,
            totals: s.totalsOf(v.id),
            currency: _currency,
            onPressed: () => widget.onOpen(context, v),
          );
        },
      ),
    );
  }
}

class _VendorRow extends StatelessWidget {
  const _VendorRow({
    required this.vendor,
    required this.totals,
    required this.currency,
    required this.onPressed,
    super.key,
  });

  final Vendor vendor;
  final VendorTotals totals;
  final CurrencyCode currency;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final int owed = totals.owedMinor;
    final String meta = <String>[
      if (vendor.phone.isNotEmpty) vendor.phone,
      if (totals.lastOn != null)
        VendorStrings.rowSince.tr(args: <String>[VendorWords.day(totals.lastOn!)]),
    ].join(' · ');
    return AppPressable(
      onPressed: onPressed,
      radius: 0,
      semanticLabel: '${vendor.name} · ${VendorWords.owed(owed, currency)}',
      builder: (BuildContext context, PressState p) => Container(
        constraints: const BoxConstraints(minHeight: AppSizes.rowDesktop),
        color: p.hovered || p.focused ? c.surfaceSunken : null,
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s16,
          vertical: AppSizes.s8,
        ),
        child: Row(
          spacing: AppSizes.s12,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: AppSizes.s4,
                children: <Widget>[
                  Row(
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          vendor.name,
                          overflow: TextOverflow.ellipsis,
                          style: t.bodyStrong.copyWith(
                            color: vendor.isActive ? c.textPrimary : c.textMuted,
                          ),
                        ),
                      ),
                      AppStatusChip(
                        label: VendorWords.kind(vendor.kind),
                        tone: vendor.isLab ? AppTone.info : AppTone.neutral,
                      ),
                      if (!vendor.isActive) AppStatusChip(label: VendorStrings.rowOff.tr()),
                    ],
                  ),
                  if (meta.isNotEmpty)
                    Text(
                      meta,
                      overflow: TextOverflow.ellipsis,
                      style: t.caption.copyWith(color: c.textSecondary),
                    ),
                ],
              ),
            ),
            Text(
              VendorWords.owed(owed, currency),
              style: t
                  .numeric(owed > 0 ? t.bodyStrong : t.body)
                  .copyWith(color: owed > 0 ? c.warning : (owed < 0 ? c.success : c.textMuted)),
            ),
            Icon(AppIcons.chevronEnd(context), size: 18, color: c.textMuted),
          ],
        ),
      ),
    );
  }
}
