import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart' as intl;
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pickers.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/presentation/manager/expenses_cubit.dart';

/// The list's filters (FR-025): dates (today, this week, this month or a range), branch, category,
/// account and who recorded it. Every choice has its "What is this?" hint.
class ExpenseFilters extends StatelessWidget {
  const ExpenseFilters({required this.state, super.key});

  final ExpensesState state;

  static const double _selectWidth = 200;

  @override
  Widget build(BuildContext context) {
    final ExpensesCubit cubit = context.read<ExpensesCubit>();
    final ExpensesState s = state;
    final String lang = context.locale.languageCode;
    final List<String> people = s.people.keys.toList()
      ..sort((String a, String b) => s.people[a]!.compareTo(s.people[b]!));
    return Wrap(
      spacing: AppSizes.s16,
      runSpacing: AppSizes.s12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        AppSegmented<ExpensePeriod>(
          key: const ValueKey<String>('expenses_period'),
          label: ExpenseStrings.listDates.tr(),
          help: ExpenseStrings.listDatesHelp.tr(),
          segments: <AppSegment<ExpensePeriod>>[
            AppSegment<ExpensePeriod>(
              value: ExpensePeriod.today,
              label: ExpenseStrings.listToday.tr(),
            ),
            AppSegment<ExpensePeriod>(
              value: ExpensePeriod.week,
              label: ExpenseStrings.listWeek.tr(),
            ),
            AppSegment<ExpensePeriod>(
              value: ExpensePeriod.month,
              label: ExpenseStrings.listMonth.tr(),
            ),
            AppSegment<ExpensePeriod>(
              value: ExpensePeriod.custom,
              label: ExpenseStrings.listCustom.tr(),
            ),
          ],
          value: s.period,
          onChanged: (ExpensePeriod p) =>
              p == ExpensePeriod.custom ? _pickRange(context, cubit) : cubit.setPeriod(p),
        ),
        if (s.period == ExpensePeriod.custom)
          AppButton(
            key: const ValueKey<String>('expenses_range'),
            label: _rangeLabel(s, lang),
            icon: AppIcons.calendar,
            variant: AppButtonVariant.secondary,
            help: ExpenseStrings.listPickRange.tr(),
            onPressed: () => _pickRange(context, cubit),
          ),
        if (s.branches.length > 1)
          _select<DoctorBranchEntity>(
            key: 'expenses_branch',
            label: ExpenseStrings.listBranch.tr(),
            help: ExpenseStrings.listBranchHelp.tr(),
            all: ExpenseStrings.listAllBranches.tr(),
            items: s.branches,
            labelOf: (DoctorBranchEntity b) => b.name,
            selected: (DoctorBranchEntity b) => b.id == s.filter.branchId,
            onChanged: (DoctorBranchEntity? b) => cubit.setBranch(b?.id),
          ),
        _select<ExpenseCategory>(
          key: 'expenses_category',
          label: ExpenseStrings.listCategory.tr(),
          help: ExpenseStrings.listCategoryHelp.tr(),
          all: ExpenseStrings.listAllCategories.tr(),
          items: s.categories,
          labelOf: (ExpenseCategory c) => c.name(lang),
          selected: (ExpenseCategory c) => c.id == s.filter.categoryId,
          onChanged: (ExpenseCategory? c) => cubit.setCategory(c?.id),
        ),
        _select<ExpenseAccount>(
          key: 'expenses_account',
          label: ExpenseStrings.listAccount.tr(),
          help: ExpenseStrings.listAccountHelp.tr(),
          all: ExpenseStrings.listAllAccounts.tr(),
          items: s.accounts,
          labelOf: (ExpenseAccount a) => a.name,
          selected: (ExpenseAccount a) => a.id == s.filter.accountId,
          onChanged: (ExpenseAccount? a) => cubit.setAccount(a?.id),
        ),
        _select<String>(
          key: 'expenses_recorded_by',
          label: ExpenseStrings.listRecordedBy.tr(),
          help: ExpenseStrings.listRecordedByHelp.tr(),
          all: ExpenseStrings.listEveryone.tr(),
          items: people,
          labelOf: (String id) => s.people[id] ?? '',
          selected: (String id) => id == s.filter.recordedBy,
          onChanged: (String? id) => cubit.setRecordedBy(id),
        ),
      ],
    );
  }

  /// A select whose first row is "All …" (null).
  static Widget _select<T extends Object>({
    required String key,
    required String label,
    required String help,
    required String all,
    required List<T> items,
    required String Function(T item) labelOf,
    required bool Function(T item) selected,
    required ValueChanged<T?> onChanged,
  }) {
    T? value;
    for (final T i in items) {
      if (selected(i)) {
        value = i;
      }
    }
    return SizedBox(
      width: _selectWidth,
      child: AppSelect<T?>(
        key: ValueKey<String>(key),
        label: label,
        help: help,
        placeholder: all,
        items: <T?>[null, ...items],
        labelOf: (T? i) => i == null ? all : labelOf(i),
        value: value,
        onChanged: onChanged,
      ),
    );
  }

  static String _rangeLabel(ExpensesState s, String lang) {
    final intl.DateFormat f = intl.DateFormat.yMMMd(lang);
    final DateTime? from = DateTime.tryParse(s.filter.fromDay);
    final DateTime? to = DateTime.tryParse(s.filter.toDay);
    if (from == null || to == null) {
      return ExpenseStrings.listPickRange.tr();
    }
    return from == to ? f.format(from) : '${f.format(from)} – ${f.format(to)}';
  }

  /// Asks for the first day, then the last day (not before the first, not after today).
  static Future<void> _pickRange(BuildContext context, ExpensesCubit cubit) async {
    final DateTime today = cubit.today();
    final DateTime? from = await showAppDatePicker(
      context,
      initial: DateTime.tryParse(cubit.state.filter.fromDay),
      lastDate: today,
      weekStart: cubit.weekStart,
    );
    if (from == null || !context.mounted) {
      return;
    }
    final DateTime? to = await showAppDatePicker(
      context,
      initial: today,
      firstDate: from,
      lastDate: today,
      weekStart: cubit.weekStart,
    );
    if (!context.mounted) {
      return;
    }
    cubit.setRange(from, to ?? from);
  }
}
