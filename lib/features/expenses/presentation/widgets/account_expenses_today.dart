import 'dart:ui' as ui;

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';
import 'package:synapse/features/expenses/domain/account_expense_total.dart';
import 'package:synapse/features/expenses/domain/expense_filter.dart';
import 'package:synapse/features/expenses/domain/expenses_usecases.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';

/// Today's expenses per non-drawer account (specs/014 FR-015, T023), read from this PC's synced
/// expenses, so it works offline. Placed under the account totals; shows nothing when there are none.
class AccountExpensesToday extends StatefulWidget {
  const AccountExpensesToday({required this.currency, super.key});

  final CurrencyCode currency;

  @override
  State<AccountExpensesToday> createState() => _AccountExpensesTodayState();
}

class _AccountExpensesTodayState extends State<AccountExpensesToday> {
  WatchAccountExpensesUsecase? _usecase;
  String _day = '';

  @override
  void initState() {
    super.initState();
    if (getIt.isRegistered<WatchAccountExpensesUsecase>() && getIt.isRegistered<ClockService>()) {
      _day = ExpenseFilter.day(getIt<ClockService>().now().toLocal());
      _usecase = getIt<WatchAccountExpensesUsecase>();
    }
  }

  @override
  Widget build(BuildContext context) {
    final WatchAccountExpensesUsecase? usecase = _usecase;
    if (usecase == null) {
      return const SizedBox.shrink();
    }
    return AppWatchBuilder<Either<Failure, List<AccountExpenseTotal>>>(
      watch: () => usecase(params: _day),
      watchKey: _day,
      builder: (BuildContext context, AsyncSnapshot<Either<Failure, List<AccountExpenseTotal>>> snap) {
        final List<AccountExpenseTotal> list =
            snap.data?.fold(
              (_) => const <AccountExpenseTotal>[],
              (List<AccountExpenseTotal> v) => v,
            ) ??
            const <AccountExpenseTotal>[];
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        final AppColors c = context.colors;
        return Column(
          key: const ValueKey<String>('account_expenses_today'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            AppInfoLabel(
              label: ExpenseStrings.accountsToday.tr(),
              description: ExpenseStrings.accountsTodayDesc.tr(),
              style: context.type.subtitle,
            ),
            for (final AccountExpenseTotal t in list)
              Row(
                key: ValueKey<String>('account_expense_${t.accountId}'),
                children: <Widget>[
                  Expanded(
                    child: Text(
                      t.name.isNotEmpty ? t.name : ExpenseLabels.kind(t.kind),
                      style: context.type.body.copyWith(color: c.textPrimary),
                    ),
                  ),
                  Text(
                    // A reversal of an earlier day's expense brings money back (+).
                    '${t.totalMinor > 0 ? '−' : '+'}${ExpenseLabels.money(t.totalMinor.abs(), widget.currency)}',
                    textDirection: ui.TextDirection.ltr,
                    style: context.type.numeric(context.type.bodyStrong).copyWith(color: c.danger),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}
