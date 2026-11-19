import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/cash_settings_section.dart';
import 'package:synapse/features/setup/domain/rules/payment_presets.dart';

/// "Where does this money go?" for one non-cash payment method (specs/012 US7): the clinic's active
/// accounts that are not drawers, with "+ Add account" inline and the recommended account kind while
/// none is chosen. Saves through [MoneySettingsCubit]. Cash shows nothing: it goes to the drawer.
class MethodDestinationField extends StatelessWidget {
  const MethodDestinationField({
    required this.method,
    required this.accounts,
    this.recommendedKind,
    super.key,
  });

  final PaymentMethodEntity method;

  /// Every account of the clinic; the field keeps the active ones that are not drawers.
  final List<CashAccount> accounts;

  /// The account kind to suggest (`bank`, `wallet` …); defaults to the method kind's usual one.
  final String? recommendedKind;

  static String kindLabel(String kind) => switch (kind) {
    'bank' => CashStrings.accountBank,
    'wallet' => CashStrings.accountWallet,
    'safe' => CashStrings.accountSafe,
    _ => CashStrings.accountOwner,
  }.tr();

  @override
  Widget build(BuildContext context) {
    if (method.kind == PaymentMethodKind.cash) {
      return const SizedBox.shrink();
    }
    final String lang = context.locale.languageCode;
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final List<CashAccount> choices = <CashAccount>[
      for (final CashAccount a in accounts)
        if (a.isActive && a.kind != CashAccountKind.drawer) a,
    ];
    CashAccount? current;
    for (final CashAccount a in choices) {
      if (a.id == method.destAccountId) {
        current = a;
      }
    }
    final String recommended =
        recommendedKind ?? PaymentPresets.recommendedAccountKind(method.kind.name) ?? 'bank';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Semantics(
          label: MoneySettingsStrings.destLabel.tr(),
          child: AppSelect<CashAccount>(
            key: ValueKey<String>('method_dest_${method.code}'),
            items: choices,
            labelOf: (CashAccount a) => accountLabel(a, lang),
            value: current,
            placeholder: MoneySettingsStrings.destNone.tr(),
            label: MoneySettingsStrings.destLabel.tr(),
            help: MoneySettingsStrings.destHelp.tr(),
            onChanged: (CashAccount a) => unawaited(cubit.setMethodDestination(method.id, a.id)),
            onAddNew: () => unawaited(_add(context, cubit, recommended)),
            addNewLabel: MoneySettingsStrings.destAdd.tr(),
          ),
        ),
        if (current == null)
          Text(
            MoneySettingsStrings.destRecommended.tr(args: <String>[kindLabel(recommended)]),
            style: context.type.caption.copyWith(color: context.colors.textSecondary),
          ),
      ],
    );
  }

  Future<void> _add(BuildContext context, MoneySettingsCubit cubit, String kind) async {
    final SaveAccountParams? p = await showDialog<SaveAccountParams>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (_) => CashAccountDialog(initialKind: kind == 'owner' ? 'owner' : kind),
    );
    if (p != null) {
      await cubit.addAccountFor(method.id, p);
    }
  }
}
