import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/presentation/manager/expenses_cubit.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_details.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_filters.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_row.dart';

/// The expenses screen (specs/014 FR-025, contracts/ui-contract.md "Expenses screen"): filters,
/// the list newest first with its total, and the details of one expense in a side panel (a sheet on
/// narrow windows). Needs an [ExpensesCubit] above it.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({
    required this.currency,
    this.reverseReasons = ClinicRules.defaultExpenseReverseReasons,
    this.onAdd,
    this.showMonth = false,
    this.dueStrip,
    this.photoBuilder,
    super.key,
  });

  /// The clinic's currency code (`EGP`, `SAR`…).
  final String currency;

  /// The clinic's `expense_reverse` reasons, offered in "Reverse…".
  final List<Reason> reverseReasons;

  /// Opens the full form ("Add expense"); null hides the button.
  final void Function(BuildContext context)? onAdd;

  /// Offers "This month" (members with `cash.oversee`).
  final bool showMonth;

  /// The recurring expenses that are due, shown above the filters.
  final Widget? dueStrip;

  /// Shows the bill photo in the details panel.
  final Widget? Function(Expense expense)? photoBuilder;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  /// Content wide enough to keep the details beside the list.
  static const double _panelBreakpoint = 1000;
  static const double _panelWidth = 380;

  late final CurrencyCode _currency = CurrencyCode.of(widget.currency);
  bool _sheetOpen = false;

  ExpenseDetails get _details => ExpenseDetails(
    currency: _currency,
    reverseReasons: widget.reverseReasons,
    photoBuilder: widget.photoBuilder,
  );

  Future<void> _openSheet(ExpensesCubit cubit) async {
    if (_sheetOpen) {
      return;
    }
    _sheetOpen = true;
    await showAppSideSheet<void>(
      context,
      builder: (BuildContext sheetContext) => BlocProvider<ExpensesCubit>.value(
        value: cubit,
        child: AppSideSheet(
          title: ExpenseStrings.detailsTitle.tr(),
          closeTooltip: CommonStrings.close.tr(),
          onCloseRequested: () => Navigator.of(sheetContext).pop(),
          child: _details,
        ),
      ),
    );
    _sheetOpen = false;
    cubit.select(null);
  }

  @override
  Widget build(BuildContext context) {
    final ExpensesCubit cubit = context.read<ExpensesCubit>();
    return BlocBuilder<ExpensesCubit, ExpensesState>(
      builder: (BuildContext context, ExpensesState s) {
        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final bool wide = box.maxWidth >= _panelBreakpoint;
            final Widget main = Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(context),
                if (widget.dueStrip != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
                    child: widget.dueStrip,
                  ),
                ExpenseFilters(state: s),
                const SizedBox(height: AppSizes.s16),
                Expanded(
                  child: _list(context, s, (String id) {
                    cubit.select(id);
                    if (!wide) {
                      unawaited(_openSheet(cubit));
                    }
                  }),
                ),
              ],
            );
            if (!wide || s.selected == null) {
              return main;
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s16,
              children: <Widget>[
                Expanded(child: main),
                SizedBox(width: _panelWidth, child: _panel(context, cubit)),
              ],
            );
          },
        );
      },
    );
  }

  Widget _header(BuildContext context) {
    final void Function(BuildContext)? onAdd = widget.onAdd;
    return AppPageHeader(
      title: ExpenseStrings.title.tr(),
      help: ExpenseStrings.listHelp.tr(),
      primaryAction: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        children: <Widget>[
          if (widget.showMonth)
            AppButton(
              key: const ValueKey<String>('expenses_this_month'),
              label: ExpenseStrings.listThisMonth.tr(),
              icon: AppIcons.reports,
              variant: AppButtonVariant.secondary,
              onPressed: () => context.go(AppRoutes.expensesMonth),
            ),
          // Labs and suppliers: their bills on account and what the clinic still owes them.
          AppButton(
            key: const ValueKey<String>('expenses_vendors'),
            label: VendorStrings.open.tr(),
            icon: AppIcons.contactCard,
            variant: AppButtonVariant.secondary,
            onPressed: () => context.go(AppRoutes.vendors),
          ),
          if (onAdd != null)
            AppButton(
              key: const ValueKey<String>('expenses_add'),
              label: ExpenseStrings.listAdd.tr(),
              icon: AppIcons.add,
              onPressed: () => onAdd(context),
            ),
        ],
      ),
    );
  }

  Widget _panel(BuildContext context, ExpensesCubit cubit) {
    final AppColors c = context.colors;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSizes.s20,
              AppSizes.s12,
              AppSizes.s8,
              AppSizes.s12,
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    ExpenseStrings.detailsTitle.tr(),
                    style: context.type.title.copyWith(color: c.textPrimary),
                  ),
                ),
                AppIconButton(
                  key: const ValueKey<String>('expense_details_close'),
                  icon: AppIcons.close,
                  tooltip: CommonStrings.close.tr(),
                  onPressed: () => cubit.select(null),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: c.border),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.s20),
              child: _details,
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, ExpensesState s, ValueChanged<String> onOpen) {
    if (!s.loaded) {
      return const AppSkeleton();
    }
    if (s.failure != null && s.expenses.isEmpty) {
      return AppErrorState(
        message: ExpenseStrings.listFailed.tr(),
        retryLabel: ExpenseStrings.listRetry.tr(),
        onRetry: context.read<ExpensesCubit>().retry,
      );
    }
    if (s.expenses.isEmpty) {
      final void Function(BuildContext)? onAdd = widget.onAdd;
      return AppEmptyState(
        icon: AppIcons.receipt,
        title: ExpenseStrings.listEmpty.tr(),
        body: ExpenseStrings.listEmptyBody.tr(),
        action: onAdd == null
            ? null
            : AppButton(
                label: ExpenseStrings.listAdd.tr(),
                icon: AppIcons.add,
                variant: AppButtonVariant.secondary,
                onPressed: () => onAdd(context),
              ),
      );
    }
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          Expanded(
            child: ListView.separated(
              itemCount: s.expenses.length,
              separatorBuilder: (BuildContext _, int _) => Divider(height: 1, color: c.border),
              itemBuilder: (BuildContext context, int i) {
                final Expense e = s.expenses[i];
                return ExpenseRow(
                  key: ValueKey<String>('expense_${e.id}'),
                  expense: e,
                  categoryName:
                      s.category(e.categoryId)?.name(lang) ??
                      ExpenseStrings.monthUnknownCategory.tr(),
                  accountName: s.account(e.accountId) == null
                      ? ''
                      : ExpenseLabels.account(s.account(e.accountId)!),
                  currency: _currency,
                  selected: e.id == s.selectedId,
                  onPressed: () => onOpen(e.id),
                );
              },
            ),
          ),
          // The total of what is listed, in a footer that stays put (FR-024, FR-025).
          Container(
            key: const ValueKey<String>('expenses_total'),
            padding: const EdgeInsetsDirectional.symmetric(
              horizontal: AppSizes.s16,
              vertical: AppSizes.s12,
            ),
            decoration: BoxDecoration(
              color: c.surfaceSunken,
              border: BorderDirectional(top: BorderSide(color: c.border)),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(AppSizes.rLg)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${ExpenseStrings.listTotal.tr()} (${s.expenses.length})',
                    style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                ),
                AppMoney(
                  Money(s.totalMinor, _currency),
                  style: context.type
                      .numeric(context.type.bodyStrong)
                      .copyWith(color: c.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
