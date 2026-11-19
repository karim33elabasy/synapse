import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/expenses/presentation/widgets/account_expenses_today.dart';

/// The owner's account totals for today (specs/012 T057): card, InstaPay, wallet and transfer money by
/// the account it went to, read from the server's `account_money` view. Offline it says "Needs the
/// internet"; cash stays in each PC's cash day. Under them, today's expenses per account (specs/014
/// T023), read from this PC's data.
class AccountTotalsSection extends StatefulWidget {
  const AccountTotalsSection({required this.load, required this.currency, super.key});

  final Future<Either<Failure, List<AccountMoney>>> Function() load;
  final CurrencyCode currency;

  @override
  State<AccountTotalsSection> createState() => _AccountTotalsSectionState();
}

class _AccountTotalsSectionState extends State<AccountTotalsSection> {
  late Future<Either<Failure, List<AccountMoney>>> _totals = widget.load();

  void _refresh() => setState(() => _totals = widget.load());

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return AppSection(
      title: MoneySettingsStrings.accountsTitle.tr(),
      description: MoneySettingsStrings.accountsDesc.tr(),
      action: AppButton(
        key: const ValueKey<String>('account_totals_refresh'),
        label: MoneySettingsStrings.accountsRefresh.tr(),
        variant: AppButtonVariant.ghost,
        onPressed: _refresh,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          FutureBuilder<Either<Failure, List<AccountMoney>>>(
            future: _totals,
            builder:
                (BuildContext context, AsyncSnapshot<Either<Failure, List<AccountMoney>>> snap) {
                  final Either<Failure, List<AccountMoney>>? r = snap.data;
                  if (r == null) {
                    return const AppSkeleton(rows: 2);
                  }
                  return r.fold(
                    (Failure f) => Text(
                      f.messageKey.tr(),
                      key: const ValueKey<String>('account_totals_failure'),
                      style: context.type.body.copyWith(color: c.warning),
                    ),
                    (List<AccountMoney> rows) => rows.isEmpty
                        ? Text(
                            MoneySettingsStrings.accountsEmpty.tr(),
                            style: context.type.body.copyWith(color: c.textMuted),
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: AppSizes.s8,
                            children: <Widget>[
                              for (final AccountMoney m in rows)
                                Row(
                                  key: ValueKey<String>('account_total_${m.account.id}'),
                                  children: <Widget>[
                                    Expanded(
                                      child: Text(
                                        accountLabel(m.account, lang),
                                        style: context.type.body.copyWith(color: c.textPrimary),
                                      ),
                                    ),
                                    Text(
                                      '${MoneyFormat.amount(Money(m.totalMinor, widget.currency))} '
                                      '${widget.currency.code}',
                                      style: context.type
                                          .numeric(context.type.bodyStrong)
                                          .copyWith(color: c.textPrimary),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                  );
                },
          ),
          AccountExpensesToday(currency: widget.currency),
        ],
      ),
    );
  }
}
