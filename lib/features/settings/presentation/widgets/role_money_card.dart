import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/strings/permission_strings.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/utils/money_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';

/// One role's money rights on Settings › Money (`set_role_money`): the discount limit, the most per
/// expense without approval (specs/014 T060, in the clinic's currency; empty or 0 = no limit), and
/// the money permissions.
class RoleMoneyCard extends StatefulWidget {
  const RoleMoneyCard({
    required this.role,
    required this.online,
    required this.busy,
    required this.currency,
    super.key,
  });

  final RoleMoney role;
  final bool online;
  final bool busy;
  final CurrencyCode currency;

  /// The permission keys this card edits, in order.
  static const List<String> keys = <String>[
    'visits.record',
    'billing.issue',
    'billing.collect',
    'billing.void',
    'billing.refund',
    'billing.review',
    'expenses.record',
    'expenses.manage',
  ];

  @override
  State<RoleMoneyCard> createState() => _RoleMoneyCardState();
}

class _RoleMoneyCardState extends State<RoleMoneyCard> {
  late final Set<String> _perms = <String>{...widget.role.permissions};
  late final TextEditingController _limit = TextEditingController(
    text: widget.role.maxDiscountPct?.toString() ?? '',
  );
  late final TextEditingController _expense = TextEditingController(
    text: (widget.role.maxExpenseMinor ?? 0) > 0
        ? MoneyFormat.plain(Money(widget.role.maxExpenseMinor!, widget.currency))
        : '',
  );
  String? _expenseError;

  @override
  void dispose() {
    _limit.dispose();
    _expense.dispose();
    super.dispose();
  }

  Widget _perm(String key, String label, String help, [String? description]) => AppCheckbox(
    key: ValueKey<String>('perm_${widget.role.key}_$key'),
    value: _perms.contains(key),
    // The owner always keeps the right to decide items in To review.
    onChanged: widget.role.key == 'owner' && key == 'billing.review'
        ? null
        : (bool v) => setState(() {
            v ? _perms.add(key) : _perms.remove(key);
            // Managing expenses includes recording them (the permission catalogue's rule).
            if (v && key == 'expenses.manage') {
              _perms.add('expenses.record');
            }
            if (!v && key == 'expenses.record') {
              _perms.remove('expenses.manage');
            }
          }),
    label: label,
    help: help,
    description: description,
  );

  /// The expense limit typed, in minor units: 0 for none, null while the text is not an amount.
  int? get _expenseMinor {
    final String t = _expense.text.trim();
    if (t.isEmpty) {
      return 0;
    }
    return MoneyInput.parse(t, widget.currency).fold((_) => null, (Money m) => m.minor);
  }

  void _save(MoneySettingsCubit cubit) {
    final String t = _limit.text.trim();
    final int? pct = int.tryParse(t);
    final int? expense = _expenseMinor;
    if (expense == null) {
      setState(
        () => _expenseError = MoneyInput.parse(
          _expense.text,
          widget.currency,
        ).fold((String k) => k, (_) => null),
      );
      return;
    }
    unawaited(
      cubit.saveRoleMoney(widget.role.roleId, <String, Object?>{
        for (final String k in RoleMoneyCard.keys) k: _perms.contains(k),
        'max_discount_pct': t.isEmpty ? null : (pct ?? widget.role.maxDiscountPct),
        'max_expense_minor': expense,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final bool owner = widget.role.key == 'owner';
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(
            (owner ? MoneySettingsStrings.roleOwner : MoneySettingsStrings.roleReceptionist).tr(),
            style: context.type.subtitle,
          ),
          AppTextField(
            key: ValueKey<String>('limit_${widget.role.key}'),
            controller: _limit,
            label: MoneySettingsStrings.maxDiscount.tr(),
            help: MoneySettingsStrings.infoMaxDiscount.tr(),
            description: MoneySettingsStrings.descMaxDiscount.tr(),
            ltr: true,
          ),
          AppTextField(
            key: ValueKey<String>('expense_limit_${widget.role.key}'),
            controller: _expense,
            label: RolesStrings.rolesLimitExpense.tr(),
            help: RolesStrings.rolesInfoExpense.tr(),
            description: RolesStrings.rolesDescExpense.tr(),
            hint: (_expenseMinor ?? -1) == 0
                ? RolesStrings.rolesExpenseNoLimit.tr()
                : widget.currency.code,
            errorText: _expenseError?.tr(),
            kind: AppTextFieldKind.number,
            onChanged: (_) => setState(() => _expenseError = null),
          ),
          _perm(
            'visits.record',
            MoneySettingsStrings.permVisits.tr(),
            MoneySettingsStrings.infoPermVisits.tr(),
            MoneySettingsStrings.descPermVisits.tr(),
          ),
          _perm(
            'billing.issue',
            MoneySettingsStrings.permIssue.tr(),
            MoneySettingsStrings.infoPermIssue.tr(),
            MoneySettingsStrings.descPermIssue.tr(),
          ),
          _perm(
            'billing.collect',
            MoneySettingsStrings.permCollect.tr(),
            MoneySettingsStrings.infoPermCollect.tr(),
            MoneySettingsStrings.descPermCollect.tr(),
          ),
          _perm(
            'billing.void',
            MoneySettingsStrings.permVoid.tr(),
            MoneySettingsStrings.infoPermVoid.tr(),
            MoneySettingsStrings.descPermVoid.tr(),
          ),
          _perm(
            'billing.refund',
            MoneySettingsStrings.permRefund.tr(),
            MoneySettingsStrings.infoPermRefund.tr(),
            MoneySettingsStrings.descPermRefund.tr(),
          ),
          _perm(
            'billing.review',
            MoneySettingsStrings.permReview.tr(),
            MoneySettingsStrings.infoPermReview.tr(),
            MoneySettingsStrings.descPermReview.tr(),
          ),
          _perm(
            'expenses.record',
            PermissionStrings.permissionsExpensesRecordTitle.tr(),
            PermissionStrings.permissionsExpensesRecordHint.tr(),
          ),
          _perm(
            'expenses.manage',
            PermissionStrings.permissionsExpensesManageTitle.tr(),
            PermissionStrings.permissionsExpensesManageHint.tr(),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: ValueKey<String>('role_save_${widget.role.key}'),
              label: MoneySettingsStrings.saveButton.tr(),
              isLoading: widget.busy,
              onPressed: widget.online && !widget.busy ? () => _save(cubit) : null,
            ),
          ),
        ],
      ),
    );
  }
}
