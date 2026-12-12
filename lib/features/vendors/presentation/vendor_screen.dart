import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_statement.dart';
import 'package:synapse/features/vendors/presentation/manager/vendor_cubit.dart';
import 'package:synapse/features/vendors/presentation/vendor_form_sheet.dart';
import 'package:synapse/features/vendors/presentation/vendor_words.dart';

/// One vendor: who they are, what they billed, what was paid and what the clinic owes, then the
/// statement line by line (newest first) with the balance after each line. Needs a [VendorCubit].
class VendorScreen extends StatelessWidget {
  const VendorScreen({
    required this.currency,
    required this.onBack,
    this.onAddBill,
    this.onPay,
    this.onPrint,
    this.photoBuilder,
    this.canEdit = true,
    this.canReverse,
    super.key,
  });

  final String currency;
  final VoidCallback onBack;

  /// Opens "Record a bill" (null hides the button).
  final void Function(BuildContext context, Vendor vendor)? onAddBill;

  /// Opens the payment (an expense from a money account) for what is owed (null hides the button).
  final void Function(BuildContext context, Vendor vendor, int owedMinor)? onPay;

  /// Prints the statement, or saves it as a PDF when [save] (null hides both).
  final Future<bool> Function(
    BuildContext context,
    Vendor vendor,
    VendorStatement statement, {
    required bool save,
  })?
  onPrint;

  /// Shows a bill's picture or PDF in its details.
  final Widget? Function(VendorBill bill)? photoBuilder;
  final bool canEdit;

  /// Whether this member may cancel [bill] (null: nobody).
  final bool Function(VendorBill bill)? canReverse;

  @override
  Widget build(BuildContext context) {
    final CurrencyCode cur = CurrencyCode.of(currency);
    final VendorCubit cubit = context.read<VendorCubit>();
    return BlocBuilder<VendorCubit, VendorState>(
      builder: (BuildContext context, VendorState s) {
        final Vendor? v = s.vendor;
        if (!s.loaded) {
          return const AppSkeleton();
        }
        if (v == null) {
          return AppEmptyState(
            icon: AppIcons.search,
            title: VendorStrings.oneMissing.tr(),
            action: AppButton(
              label: VendorStrings.back.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: onBack,
            ),
          );
        }
        final VendorStatement st = s.statement;
        final String sub = <String>[
          VendorWords.kind(v.kind),
          if (v.phone.isNotEmpty) v.phone,
          if (v.phone2.isNotEmpty) v.phone2,
          if (v.address.isNotEmpty) v.address,
        ].join(' · ');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              title: v.name,
              subtitle: sub,
              help: VendorStrings.oneStatementHelp.tr(),
              leading: AppButton(
                key: const ValueKey<String>('vendor_back'),
                label: VendorStrings.back.tr(),
                icon: AppIcons.back(context),
                variant: AppButtonVariant.ghost,
                onPressed: onBack,
              ),
              primaryAction: Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  if (canEdit)
                    AppButton(
                      key: const ValueKey<String>('vendor_edit'),
                      label: VendorStrings.oneEdit.tr(),
                      help: VendorStrings.oneEditHelp.tr(),
                      icon: AppIcons.edit,
                      variant: AppButtonVariant.ghost,
                      onPressed: () => unawaited(
                        openVendorForm(
                          context,
                          vendor: v,
                          categories: s.categories,
                          save: cubit.save,
                          defaultCategoryFor: cubit.defaultCategoryFor,
                        ),
                      ),
                    ),
                  if (onPrint != null && st.entries.isNotEmpty) ...<Widget>[
                    AppButton(
                      key: const ValueKey<String>('vendor_save_pdf'),
                      label: VendorStrings.oneSavePdf.tr(),
                      help: VendorStrings.oneSavePdfHelp.tr(),
                      icon: AppIcons.download,
                      variant: AppButtonVariant.ghost,
                      onPressed: () => unawaited(_print(context, v, st, save: true)),
                    ),
                    AppButton(
                      key: const ValueKey<String>('vendor_print'),
                      label: VendorStrings.onePrint.tr(),
                      help: VendorStrings.onePrintHelp.tr(),
                      icon: AppIcons.printer,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(_print(context, v, st, save: false)),
                    ),
                  ],
                  if (onAddBill != null)
                    AppButton(
                      key: const ValueKey<String>('vendor_add_bill'),
                      label: VendorStrings.oneAddBill.tr(),
                      help: VendorStrings.oneAddBillHelp.tr(),
                      icon: AppIcons.receipt,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => onAddBill!(context, v),
                    ),
                  if (onPay != null)
                    AppButton(
                      key: const ValueKey<String>('vendor_pay'),
                      label: VendorStrings.onePay.tr(),
                      help: VendorStrings.onePayHelp.tr(),
                      icon: AppIcons.wallet,
                      onPressed: () => onPay!(context, v, st.totals.owedMinor),
                    ),
                ],
              ),
            ),
            if (v.notes.isNotEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                child: Text(
                  v.notes,
                  style: context.type.body.copyWith(color: context.colors.textSecondary),
                ),
              ),
            _kpis(st.totals, cur),
            const SizedBox(height: AppSizes.s16),
            Expanded(child: _lines(context, cubit, st, cur)),
          ],
        );
      },
    );
  }

  Future<void> _print(
    BuildContext context,
    Vendor v,
    VendorStatement st, {
    required bool save,
  }) async {
    final bool ok = await onPrint!(context, v, st, save: save);
    if (!ok && !save && context.mounted) {
      AppToast.show(context, message: VendorStrings.onePrintFailed.tr(), tone: AppTone.warning);
    }
  }

  Widget _kpis(VendorTotals t, CurrencyCode cur) => Wrap(
    spacing: AppSizes.s12,
    runSpacing: AppSizes.s12,
    children: <Widget>[
      SizedBox(
        width: 240,
        child: AppKpiTile(
          key: const ValueKey<String>('vendor_kpi_owed'),
          label: (t.owedMinor < 0 ? VendorStrings.kpiAhead : VendorStrings.oneOwed).tr(),
          value: ExpenseLabels.money(t.owedMinor.abs(), cur),
          help: VendorStrings.oneOwedHelp.tr(),
          footer: t.oldestUnpaidOn == null
              ? null
              : Builder(
                  builder: (BuildContext context) => Text(
                    VendorStrings.rowSince.tr(args: <String>[VendorWords.day(t.oldestUnpaidOn!)]),
                    style: context.type.caption.copyWith(color: context.colors.textSecondary),
                  ),
                ),
        ),
      ),
      SizedBox(
        width: 200,
        child: AppKpiTile(
          label: VendorStrings.oneBilled.tr(),
          value: ExpenseLabels.money(t.billedMinor, cur),
          help: VendorStrings.oneBilledHelp.tr(),
        ),
      ),
      SizedBox(
        width: 200,
        child: AppKpiTile(
          label: VendorStrings.onePaid.tr(),
          value: ExpenseLabels.money(t.paidMinor, cur),
          help: VendorStrings.onePaidHelp.tr(),
        ),
      ),
      if (t.boughtMinor != 0)
        SizedBox(
          width: 200,
          child: AppKpiTile(
            label: VendorStrings.oneBought.tr(),
            value: ExpenseLabels.money(t.boughtMinor, cur),
            help: VendorStrings.oneBoughtHelp.tr(),
          ),
        ),
    ],
  );

  Widget _lines(BuildContext context, VendorCubit cubit, VendorStatement st, CurrencyCode cur) {
    if (st.entries.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.receipt,
        title: VendorStrings.oneEmptyTitle.tr(),
        body: VendorStrings.oneEmptyBody.tr(),
      );
    }
    final AppColors c = context.colors;
    final List<VendorEntry> rows = st.entries.reversed.toList();
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          _StatementHead(),
          Divider(height: 1, color: c.border),
          Expanded(
            child: ListView.separated(
              itemCount: rows.length,
              separatorBuilder: (BuildContext _, int _) => Divider(height: 1, color: c.border),
              itemBuilder: (BuildContext context, int i) {
                final VendorEntry e = rows[i];
                final VendorBill? bill = e.bill;
                return _EntryRow(
                  key: ValueKey<String>('vendor_entry_${e.id}'),
                  entry: e,
                  currency: cur,
                  onPressed: bill == null
                      ? null
                      : () => unawaited(_billDetails(context, cubit, e, bill, cur)),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _billDetails(
    BuildContext context,
    VendorCubit cubit,
    VendorEntry e,
    VendorBill bill,
    CurrencyCode cur,
  ) async {
    final bool mayReverse =
        !bill.isReversal && !bill.isReversed && (canReverse?.call(bill) ?? false);
    final Widget? photo = bill.photoPath == null ? null : photoBuilder?.call(bill);
    final bool? reverse = await showAppDialog<bool>(
      context,
      builder: (BuildContext d) => AppDialog(
        title: VendorStrings.billDetails.tr(),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s8,
          children: <Widget>[
            Text(
              '${VendorWords.day(bill.billedOn)} · ${ExpenseLabels.money(bill.amountMinor, cur)}',
              style: d.type.bodyStrong.copyWith(color: d.colors.textPrimary),
            ),
            if (VendorWords.detail(e).isNotEmpty)
              Text(
                VendorWords.detail(e),
                style: d.type.body.copyWith(color: d.colors.textSecondary),
              ),
            if (bill.dueOn != null)
              Text(
                VendorStrings.lineDue.tr(args: <String>[VendorWords.day(bill.dueOn!)]),
                style: d.type.body.copyWith(color: d.colors.textSecondary),
              ),
            if (bill.createdByName.isNotEmpty)
              Text(
                VendorStrings.billRecordedBy.tr(args: <String>[bill.createdByName]),
                style: d.type.caption.copyWith(color: d.colors.textMuted),
              ),
            ?photo,
          ],
        ),
        actions: <Widget>[
          if (mayReverse)
            AppButton(
              key: const ValueKey<String>('vendor_bill_reverse'),
              label: VendorStrings.billReverse.tr(),
              variant: AppButtonVariant.ghost,
              icon: AppIcons.undo,
              onPressed: () => Navigator.of(d).pop(true),
            ),
          AppButton(
            label: CommonStrings.close.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(d).pop(false),
          ),
        ],
      ),
    );
    if (reverse != true || !context.mounted) {
      return;
    }
    final String? reason = await showAppReasonDialog(
      context,
      title: VendorStrings.billReverseTitle.tr(),
      presets: <String>[
        VendorStrings.billReverseMistake.tr(),
        VendorStrings.billReverseReturned.tr(),
      ],
      confirmLabel: VendorStrings.billReverseConfirm.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      typedLabel: VendorStrings.billReverseReason.tr(),
    );
    if (reason == null || !context.mounted) {
      return;
    }
    final Failure? f = await cubit.reverse(bill, reason);
    if (context.mounted) {
      AppToast.show(
        context,
        message: (f?.messageKey ?? VendorStrings.billReversed).tr(),
        tone: f == null ? AppTone.success : AppTone.danger,
      );
    }
  }
}

class _StatementHead extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final TextStyle st = context.type.caption.copyWith(color: c.textSecondary);
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s16,
        vertical: AppSizes.s8,
      ),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          SizedBox(width: 96, child: Text(VendorStrings.colDate.tr(), style: st)),
          Expanded(flex: 3, child: Text(VendorStrings.colWhat.tr(), style: st)),
          _num(VendorStrings.colBilled.tr(), st),
          _num(VendorStrings.colPaid.tr(), st),
          _num(VendorStrings.colBalance.tr(), st),
        ],
      ),
    );
  }

  static Widget _num(String text, TextStyle st) => Expanded(
    flex: 2,
    child: Text(text, style: st, textAlign: TextAlign.end),
  );
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.currency, this.onPressed, super.key});

  final VendorEntry entry;
  final CurrencyCode currency;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final VendorEntry e = entry;
    final String detail = VendorWords.detail(e);
    final bool isBill = e.kind == VendorEntryKind.bill;
    final bool cancelled = isBill && (e.bill?.isReversed ?? false);
    String money(int minor) => minor == 0 ? '' : ExpenseLabels.money(minor, currency);
    final Widget row = Container(
      constraints: const BoxConstraints(minHeight: AppSizes.rowDesktop),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s16,
        vertical: AppSizes.s8,
      ),
      child: Row(
        spacing: AppSizes.s12,
        children: <Widget>[
          SizedBox(
            width: 96,
            child: Text(
              VendorWords.day(e.day),
              style: t.numeric(t.body).copyWith(color: c.textSecondary),
            ),
          ),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              spacing: AppSizes.s4,
              children: <Widget>[
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(
                      VendorWords.entryKey(e.kind).tr(),
                      style: t.bodyStrong.copyWith(color: c.textPrimary),
                    ),
                    if (isBill)
                      AppStatusChip(
                        label:
                            (cancelled
                                    ? VendorStrings.lineCancelled
                                    : e.settled
                                    ? VendorStrings.lineSettled
                                    : VendorStrings.lineOpen)
                                .tr(),
                        tone: cancelled
                            ? AppTone.neutral
                            : (e.settled ? AppTone.success : AppTone.warning),
                      ),
                    if (isBill && e.bill?.invoiceLineId != null)
                      AppStatusChip(label: VendorStrings.lineCase.tr(), tone: AppTone.info),
                    if (e.hasPhoto) Icon(AppIcons.image, size: 16, color: c.textMuted),
                  ],
                ),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
          ),
          _num(context, money(e.billedMinor), c.textPrimary),
          _num(context, money(e.paidMinor), c.success),
          _num(
            context,
            e.isSpot ? '' : ExpenseLabels.money(e.balanceMinor, currency),
            c.textPrimary,
            strong: true,
          ),
        ],
      ),
    );
    final VoidCallback? open = onPressed;
    if (open == null) {
      return row;
    }
    return AppPressable(
      onPressed: open,
      radius: 0,
      semanticLabel: VendorStrings.billDetails.tr(),
      builder: (BuildContext context, PressState p) =>
          ColoredBox(color: p.hovered || p.focused ? c.surfaceSunken : c.surface, child: row),
    );
  }

  static Widget _num(BuildContext context, String text, Color color, {bool strong = false}) {
    final AppTypography t = context.type;
    return Expanded(
      flex: 2,
      child: Text(
        text,
        textAlign: TextAlign.end,
        style: t.numeric(strong ? t.bodyStrong : t.body).copyWith(color: color),
      ),
    );
  }
}
