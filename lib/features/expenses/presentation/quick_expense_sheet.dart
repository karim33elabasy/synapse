import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/expenses/presentation/expense_problem_text.dart';
import 'package:synapse/features/expenses/presentation/manager/quick_expense_cubit.dart';
import 'package:synapse/features/expenses/presentation/quick_expense_factory.dart';
import 'package:synapse/features/expenses/presentation/widgets/bill_photo_field.dart';
import 'package:synapse/features/expenses/presentation/widgets/category_chips.dart';

/// Opens "Record an expense · from this PC's drawer" (specs/014 US1, ui-contract "Quick expense"),
/// from the desk's money card or F8. After a save it shows the toast with Undo for 10 seconds.
Future<void> showQuickExpenseSheet(BuildContext context) async {
  final QuickExpenseFactory? f = readQuickExpenseFactory(context);
  if (f == null || !f.canRecord) {
    return;
  }
  final CurrencyCode cur = CurrencyCode.of(await f.loadCurrency());
  if (!context.mounted) {
    return;
  }
  final Future<void> Function(BuildContext)? open = f.openCashDay;
  final QuickExpenseSaved? saved = await showAppSideSheet<QuickExpenseSaved>(
    context,
    width: AppSizes.sheetNarrow + 40,
    builder: (_) => BlocProvider<QuickExpenseCubit>(
      create: (_) => f.createCubit()..start(),
      // The day is opened from the page behind the sheet: its providers live there.
      child: QuickExpenseSheet(
        factory: f,
        currency: cur,
        onOpenDay: open == null ? null : () => open(context),
      ),
    ),
  );
  if (saved != null && context.mounted) {
    _savedToast(context, f, saved, cur);
  }
}

String _money(int minor, CurrencyCode cur) =>
    '${MoneyFormat.amount(Money(minor, cur))} ${cur.code}';

void _savedToast(
  BuildContext context,
  QuickExpenseFactory f,
  QuickExpenseSaved saved,
  CurrencyCode cur,
) {
  final int? expected = saved.expectedMinor;
  AppToast.show(
    context,
    message: expected == null
        ? ExpenseStrings.quickSavedShort.tr()
        : ExpenseStrings.quickSaved.tr(args: <String>[_money(expected, cur)]),
    actionLabel: ExpenseStrings.quickUndo.tr(),
    duration: const Duration(seconds: 10),
    onAction: () async {
      final bool ok = await f.undo(saved, ExpenseStrings.quickUndoReason.tr());
      if (context.mounted) {
        AppToast.show(
          context,
          message: ok ? ExpenseStrings.quickUndone.tr() : ExpenseStrings.quickUndoClosed.tr(),
          tone: ok ? AppTone.success : AppTone.warning,
        );
      }
    },
  );
}

/// The quick sheet itself: what for (chips), how much, paid to, a note, a photo, Save.
class QuickExpenseSheet extends StatefulWidget {
  const QuickExpenseSheet({
    required this.factory,
    required this.currency,
    this.onOpenDay,
    super.key,
  });

  final QuickExpenseFactory factory;
  final CurrencyCode currency;

  /// Opens this PC's cash day; null when the member may not.
  final VoidCallback? onOpenDay;

  @override
  State<QuickExpenseSheet> createState() => _QuickExpenseSheetState();
}

class _QuickExpenseSheetState extends State<QuickExpenseSheet> {
  final TextEditingController _paidTo = TextEditingController();
  bool _noteOpen = false;

  @override
  void dispose() {
    _paidTo.dispose();
    super.dispose();
  }

  String _fmt(int minor) => _money(minor, widget.currency);

  /// Why Save is off, or null when it can be pressed.
  String? _reason(QuickExpenseCubit cubit, QuickExpenseState s) {
    if (s.day == null) {
      return ExpenseStrings.quickNoDay.tr();
    }
    final ExpenseProblem? p = cubit.problem;
    if (p != null) {
      return expenseProblemText(p);
    }
    if (cubit.needsApproval && widget.factory.approvals == null) {
      return ExpenseStrings.quickOverLimit.tr(args: <String>[_fmt(cubit.limitMinor ?? 0)]);
    }
    return null;
  }

  Future<void> _save() async {
    final QuickExpenseCubit cubit = context.read<QuickExpenseCubit>();
    final QuickExpenseState s = cubit.state;
    if (s.busy || _reason(cubit, s) != null) {
      return;
    }
    String? approvalId;
    if (cubit.needsApproval) {
      final String note = s.draft.note.trim();
      final String reason = note.isNotEmpty
          ? note
          : (s.category?.name(context.locale.languageCode) ?? '');
      approvalId = await widget.factory.approvals?.ask(
        context,
        kind: ApprovalKind.expense,
        entity: 'expenses',
        entityId: cubit.expenseId,
        branchId: cubit.branchId,
        amountMinor: s.draft.amountMinor,
        reason: reason.length > 200 ? reason.substring(0, 200) : reason,
        summary: ApprovalStrings.approvalsExpenseOver.tr(args: <String>[_fmt(s.draft.amountMinor)]),
      );
      if (approvalId == null) {
        return;
      }
    }
    final QuickExpenseSaved? saved = await cubit.save(approvalId: approvalId);
    if (saved != null && mounted) {
      Navigator.of(context).pop(saved);
    }
  }

  @override
  Widget build(BuildContext context) {
    final QuickExpenseCubit cubit = context.read<QuickExpenseCubit>();
    return BlocBuilder<QuickExpenseCubit, QuickExpenseState>(
      builder: (BuildContext context, QuickExpenseState s) {
        final AppColors c = context.colors;
        return AppSideSheet(
          title: ExpenseStrings.quickTitle.tr(),
          closeTooltip: BillingStrings.closeSheet.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: s.day == null ? null : _footer(cubit, s),
          child: !s.loaded
              ? const AppSkeleton(rows: 4)
              : s.day == null
              ? _noDay(context)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s16,
                  children: <Widget>[
                    CategoryChips(
                      desk: s.desk,
                      all: s.categories,
                      selectedId: s.draft.categoryId,
                      onPick: cubit.pickCategory,
                      onAdd: cubit.canEditCategories ? cubit.addCategory : null,
                      onSave: cubit.canEditCategories ? cubit.saveCategory : null,
                      sameName: cubit.sameName,
                    ),
                    AppMoneyField(
                      key: const ValueKey<String>('quick_expense_amount'),
                      currency: widget.currency,
                      label: ExpenseStrings.quickAmount.tr(),
                      help: ExpenseStrings.quickAmountHelp.tr(),
                      autofocus: true,
                      suffix: Text(
                        widget.currency.code,
                        style: context.type.bodyStrong.copyWith(color: c.textSecondary),
                      ),
                      onChanged: (Money? m) => cubit.setAmount(m?.minor ?? 0),
                      onSubmitted: (Money? m) {
                        cubit.setAmount(m?.minor ?? 0);
                        unawaited(_save());
                      },
                    ),
                    ..._paidToField(cubit, s),
                    if (_noteOpen)
                      AppTextField(
                        key: const ValueKey<String>('quick_expense_note'),
                        label: ExpenseStrings.quickNote.tr(),
                        help: ExpenseStrings.quickNoteHelp.tr(),
                        optionalTag: ExpenseStrings.quickOptional.tr(),
                        kind: AppTextFieldKind.multiline,
                        maxLength: ExpenseRules.maxNote,
                        autofocus: true,
                        onChanged: cubit.setNote,
                      )
                    else
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: AppButton(
                          key: const ValueKey<String>('quick_expense_add_note'),
                          label: ExpenseStrings.quickAddNote.tr(),
                          variant: AppButtonVariant.ghost,
                          icon: AppIcons.add,
                          onPressed: () => setState(() => _noteOpen = true),
                        ),
                      ),
                    if (widget.factory.keepPhoto != null)
                      BillPhotoField(
                        localPath: s.draft.photoLocalPath,
                        onChanged: cubit.setPhoto,
                        keep: widget.factory.keepPhoto!,
                      ),
                    if (s.failureKey != null)
                      AppBanner(
                        message: s.failureKey!.tr(),
                        icon: AppIcons.error,
                        fg: c.danger,
                        bg: c.dangerSoft,
                      ),
                  ],
                ),
        );
      },
    );
  }

  List<Widget> _paidToField(QuickExpenseCubit cubit, QuickExpenseState s) {
    final String typed = _paidTo.text.trim().toLowerCase();
    final List<String> hints = <String>[
      for (final String p in s.payees)
        if (p.toLowerCase() != typed && (typed.isEmpty || p.toLowerCase().contains(typed))) p,
    ].take(6).toList();
    return <Widget>[
      AppTextField(
        key: const ValueKey<String>('quick_expense_paid_to'),
        controller: _paidTo,
        label: ExpenseStrings.quickPaidTo.tr(),
        help: ExpenseStrings.quickPaidToHelp.tr(),
        optionalTag: ExpenseStrings.quickOptional.tr(),
        maxLength: ExpenseRules.maxPaidTo,
        onChanged: (String v) {
          cubit.setPaidTo(v);
          setState(() {});
        },
        onSubmitted: (_) => unawaited(_save()),
      ),
      if (hints.isNotEmpty)
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final String p in hints)
              AppChip(
                label: p,
                onPressed: () {
                  _paidTo.text = p;
                  cubit.setPaidTo(p);
                  setState(() {});
                },
              ),
          ],
        ),
    ];
  }

  Widget _noDay(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      key: const ValueKey<String>('quick_expense_no_day'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppBanner(
          message: ExpenseStrings.quickNoDay.tr(),
          icon: AppIcons.wallet,
          fg: c.warning,
          bg: c.warningSoft,
        ),
        Text(
          ExpenseStrings.quickNoDayHint.tr(),
          style: context.type.body.copyWith(color: c.textSecondary),
        ),
        if (widget.onOpenDay != null)
          AppButton(
            key: const ValueKey<String>('quick_expense_open_day'),
            label: CashStrings.openButton.tr(),
            onPressed: widget.onOpenDay,
          ),
      ],
    );
  }

  Widget _footer(QuickExpenseCubit cubit, QuickExpenseState s) {
    final String? reason = _reason(cubit, s);
    final bool ask = cubit.needsApproval;
    return AppButton(
      key: const ValueKey<String>('quick_expense_save'),
      label: ask
          ? ExpenseStrings.quickAskApproval.tr(args: <String>[_fmt(cubit.limitMinor ?? 0)])
          : ExpenseStrings.quickSave.tr(),
      expand: true,
      isLoading: s.busy,
      disabledReason: reason,
      onPressed: reason == null ? _save : null,
    );
  }
}
