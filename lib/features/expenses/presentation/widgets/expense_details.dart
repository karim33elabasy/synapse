import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_reason_dialog.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/presentation/manager/expenses_cubit.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_marks.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';

/// Every field of the selected expense, its photo, the link to its reversal or original, and
/// "Reverse…" when the member may (specs/014 FR-011, FR-012). Reads [ExpensesCubit] above it.
class ExpenseDetails extends StatelessWidget {
  const ExpenseDetails({
    required this.currency,
    required this.reverseReasons,
    this.photoBuilder,
    super.key,
  });

  final CurrencyCode currency;

  /// The clinic's `expense_reverse` reasons (hidden ones are not offered).
  final List<Reason> reverseReasons;

  /// Shows the bill photo (opened from the cloud, or "on PC A, not uploaded yet"); null shows its state.
  final Widget? Function(Expense expense)? photoBuilder;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ExpensesCubit, ExpensesState>(
      builder: (BuildContext context, ExpensesState s) {
        final Expense? e = s.selected;
        if (e == null) {
          return const SizedBox.shrink();
        }
        return _body(context, s, e);
      },
    );
  }

  Widget _body(BuildContext context, ExpensesState s, Expense e) {
    final ExpensesCubit cubit = context.read<ExpensesCubit>();
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = context.locale.languageCode;
    final String day = _day(e.spentAt, lang);
    final bool canReverse = cubit.canReverse(e);
    final bool needsDay = cubit.fromDrawer(e) && s.openDayId == null;
    final String? linkedId = e.isReversal ? e.reversesExpenseId : e.reversedBy;
    final bool linkedListed = linkedId != null && s.byId(linkedId) != null;
    String text(String? v) => (v ?? '').trim().isEmpty ? '—' : v!.trim();
    return Column(
      key: ValueKey<String>('expense_details_${e.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppMoney(
          Money(e.amountMinor, currency),
          style: t.numeric(t.display).copyWith(color: e.amountMinor < 0 ? c.danger : c.textPrimary),
        ),
        ExpenseMarks(expense: e),
        RecordNotSaved(recordIds: <String>{e.id}),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppInfoRow(
              label: ExpenseStrings.listCategory.tr(),
              value: text(s.category(e.categoryId)?.name(lang)),
            ),
            AppInfoRow(
              label: ExpenseStrings.listAccount.tr(),
              // The name, or the kind ("Owner") when the account has no name of its own (QA fix B, F21).
              value: text(
                s.account(e.accountId) == null
                    ? null
                    : ExpenseLabels.account(s.account(e.accountId)!),
              ),
            ),
            AppInfoRow(label: ExpenseStrings.detailsPaidTo.tr(), value: text(e.paidTo)),
            AppInfoRow(label: ExpenseStrings.detailsDay.tr(), value: day),
            AppInfoRow(
              label: ExpenseStrings.detailsTime.tr(),
              value:
                  '${AppFormat.date(e.createdAt.toLocal(), lang)}, ${AppFormat.time(e.createdAt.toLocal(), lang)}',
            ),
            AppInfoRow(
              label: ExpenseStrings.listRecordedBy.tr(),
              value: text(memberNameLabel(e.recordedByName)),
            ),
            if (s.branches.length > 1)
              AppInfoRow(
                label: ExpenseStrings.listBranch.tr(),
                value: text(s.branchName(e.branchId)),
              ),
            AppInfoRow(
              label: ExpenseStrings.detailsReference.tr(),
              value: text(e.reference),
              ltrValue: true,
            ),
            AppInfoRow(label: ExpenseStrings.detailsNote.tr(), value: text(e.note)),
            if (e.vatMinor != null)
              AppInfoRow(
                label: ExpenseStrings.detailsVat.tr(),
                value: MoneyFormat.amount(Money(e.vatMinor!, currency)),
                ltrValue: true,
              ),
            if ((e.supplierTaxNo ?? '').isNotEmpty)
              AppInfoRow(
                label: ExpenseStrings.detailsTaxNo.tr(),
                value: e.supplierTaxNo!,
                ltrValue: true,
              ),
            if (e.isReversal)
              AppInfoRow(label: ExpenseStrings.detailsReason.tr(), value: text(e.reason)),
          ],
        ),
        Text(ExpenseStrings.detailsPhoto.tr(), style: t.label.copyWith(color: c.textSecondary)),
        photoBuilder?.call(e) ??
            Text(switch (e.photoState) {
              PhotoState.none => ExpenseStrings.detailsPhotoNone.tr(),
              PhotoState.waiting => ExpenseStrings.detailsPhotoWaiting.tr(),
              PhotoState.uploaded => ExpenseStrings.detailsPhotoUploaded.tr(),
            }, style: t.body.copyWith(color: c.textMuted)),
        if (linkedId != null) ...<Widget>[
          Text(
            e.isReversal
                ? ExpenseStrings.detailsReverses.tr()
                : ExpenseStrings.detailsReversedBy.tr(),
            style: t.body.copyWith(color: c.textSecondary),
          ),
          if (linkedListed)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: const ValueKey<String>('expense_linked'),
                label: e.isReversal
                    ? ExpenseStrings.detailsOpenOriginal.tr()
                    : ExpenseStrings.detailsOpenReversal.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => cubit.select(linkedId),
              ),
            )
          else
            Text(
              ExpenseStrings.detailsNotListed.tr(),
              style: t.caption.copyWith(color: c.textMuted),
            ),
        ],
        if (canReverse) ...<Widget>[
          const SizedBox(height: AppSizes.s4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('expense_reverse'),
              label: ExpenseStrings.reverseButton.tr(),
              variant: AppButtonVariant.danger,
              isLoading: s.busy,
              disabledReason: needsDay ? ExpenseStrings.reverseNeedsDay.tr() : null,
              onPressed: needsDay || s.busy ? null : () => _reverse(context, e),
            ),
          ),
          if (needsDay)
            Text(ExpenseStrings.reverseNeedsDay.tr(), style: t.caption.copyWith(color: c.warning)),
        ],
      ],
    );
  }

  static String _day(String spentAt, String lang) {
    final DateTime? d = DateTime.tryParse(spentAt);
    return d == null ? spentAt : AppFormat.weekdayDateYear(d, lang);
  }

  Future<void> _reverse(BuildContext context, Expense e) async {
    final ExpensesCubit cubit = context.read<ExpensesCubit>();
    final String lang = context.locale.languageCode;
    final List<String> presets = <String>[
      for (final Reason r in reverseReasons)
        if (!r.hidden) r.textFor(lang) ?? 'booking.reasons.expense_reverse.${r.code}'.tr(),
    ];
    final String? reason = await showAppReasonDialog(
      context,
      title: ExpenseStrings.reverseTitle.tr(),
      body: ExpenseStrings.reverseBody.tr(),
      presets: presets,
      confirmLabel: ExpenseStrings.reverseConfirm.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      typedLabel: ExpenseStrings.reverseTyped.tr(),
    );
    if (reason == null || !context.mounted) {
      return;
    }
    final Failure? f = await cubit.reverse(e, reason);
    if (!context.mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f == null ? ExpenseStrings.reverseDone.tr() : f.messageKey.tr(),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
  }
}
