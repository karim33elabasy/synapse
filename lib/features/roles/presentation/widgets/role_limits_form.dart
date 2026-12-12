import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/role_limits.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/utils/money_input.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// Limits of a role: discount, days back, the most per expense, branches and approve-up-to. Reports every change as a
/// new [RoleLimits]; [errorKey] (from `RoleLimits.validate`) marks the field at fault.
class RoleLimitsForm extends StatefulWidget {
  const RoleLimitsForm({
    required this.limits,
    required this.onChanged,
    required this.branches,
    required this.mode,
    this.canApprove = false,
    this.enabled = true,
    this.errorKey,
    this.currency = const CurrencyCode('EGP', 2),
    super.key,
  });

  final RoleLimits limits;
  final ValueChanged<RoleLimits> onChanged;
  final List<BranchEntity> branches;
  final DiscountLimitMode mode;
  final bool canApprove;
  final bool enabled;
  final String? errorKey;

  /// The clinic's currency: the expense limit is typed in it (specs/014 T060).
  final CurrencyCode currency;

  @override
  State<RoleLimitsForm> createState() => _RoleLimitsFormState();
}

class _RoleLimitsFormState extends State<RoleLimitsForm> {
  late final TextEditingController _discount = TextEditingController(
    text:
        '${widget.mode == DiscountLimitMode.amount ? (widget.limits.maxDiscountMinor ?? 0) : widget.limits.maxDiscountPct}',
  );
  late final TextEditingController _days = TextEditingController(
    text: widget.limits.editDaysBack?.toString() ?? '',
  );
  late final TextEditingController _approve = TextEditingController(
    text: '${widget.limits.canApproveUpToPct}',
  );
  late final TextEditingController _expense = TextEditingController(
    text: (widget.limits.maxExpenseMinor ?? 0) > 0
        ? MoneyFormat.plain(Money(widget.limits.maxExpenseMinor!, widget.currency))
        : '',
  );
  String? _expenseError;

  @override
  void dispose() {
    _discount.dispose();
    _days.dispose();
    _approve.dispose();
    _expense.dispose();
    super.dispose();
  }

  RoleLimits _with({
    int? pct,
    int? minor,
    Object? days = _keep,
    BranchScope? branches,
    int? approve,
    Object? expense = _keep,
  }) {
    final RoleLimits l = widget.limits;
    return RoleLimits(
      maxDiscountPct: pct ?? l.maxDiscountPct,
      maxDiscountMinor: minor ?? l.maxDiscountMinor,
      editDaysBack: identical(days, _keep) ? l.editDaysBack : days as int?,
      branches: branches ?? l.branches,
      canApproveUpToPct: approve ?? l.canApproveUpToPct,
      maxExpenseMinor: identical(expense, _keep) ? l.maxExpenseMinor : expense as int?,
    );
  }

  /// Empty or 0 means no limit; anything else is read as an amount in the clinic's currency.
  void _onExpense(String v) {
    if (v.trim().isEmpty) {
      setState(() => _expenseError = null);
      widget.onChanged(_with(expense: 0));
      return;
    }
    MoneyInput.parse(v, widget.currency).fold((String key) => setState(() => _expenseError = key), (
      Money m,
    ) {
      setState(() => _expenseError = null);
      widget.onChanged(_with(expense: m.minor));
    });
  }

  static const Object _keep = Object();

  @override
  Widget build(BuildContext context) {
    final String? err = widget.errorKey;
    final bool amount = widget.mode == DiscountLimitMode.amount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppTextField(
                key: const ValueKey<String>('limit_discount'),
                controller: _discount,
                label:
                    (amount
                            ? RolesStrings.rolesLimitDiscountAmount
                            : RolesStrings.rolesLimitDiscount)
                        .tr(),
                help: RolesStrings.rolesInfoDiscount.tr(),
                description: RolesStrings.rolesDescDiscount.tr(),
                enabled: widget.enabled,
                errorText: err == 'max_discount_pct'
                    ? RolesStrings.rolesErrApproveLimit.tr()
                    : null,
                kind: AppTextFieldKind.number,
                onChanged: (String v) {
                  final int n = int.tryParse(v) ?? 0;
                  widget.onChanged(amount ? _with(minor: n) : _with(pct: n));
                },
              ),
              const SizedBox(height: AppSizes.s12),
              AppTextField(
                key: const ValueKey<String>('limit_days'),
                controller: _days,
                label: RolesStrings.rolesLimitDaysBack.tr(),
                help: RolesStrings.rolesInfoDaysBack.tr(),
                description: RolesStrings.rolesDescDaysBack.tr(),
                // What the typed number means, in words.
                hint: _days.text.isEmpty
                    ? RolesStrings.rolesDaysUnlimited.tr()
                    : (int.tryParse(_days.text) ?? 0) == 0
                    ? RolesStrings.rolesDaysToday.tr()
                    : RolesStrings.rolesDaysN.counted((int.tryParse(_days.text) ?? 0)),
                enabled: widget.enabled,
                kind: AppTextFieldKind.number,
                onChanged: (String v) {
                  setState(() {});
                  widget.onChanged(_with(days: v.isEmpty ? null : int.tryParse(v) ?? 0));
                },
              ),
              const SizedBox(height: AppSizes.s12),
              AppTextField(
                key: const ValueKey<String>('limit_expense'),
                controller: _expense,
                label: RolesStrings.rolesLimitExpense.tr(),
                help: RolesStrings.rolesInfoExpense.tr(),
                description: RolesStrings.rolesDescExpense.tr(),
                hint:
                    _expense.text.trim().isEmpty || (int.tryParse(_expense.text.trim()) ?? -1) == 0
                    ? RolesStrings.rolesExpenseNoLimit.tr()
                    : widget.currency.code,
                enabled: widget.enabled,
                errorText: _expenseError?.tr(),
                kind: AppTextFieldKind.number,
                onChanged: _onExpense,
              ),
              if (widget.canApprove) ...<Widget>[
                const SizedBox(height: AppSizes.s12),
                AppTextField(
                  key: const ValueKey<String>('limit_approve'),
                  controller: _approve,
                  label: RolesStrings.rolesLimitApprove.tr(),
                  help: RolesStrings.rolesInfoApprove.tr(),
                  description: RolesStrings.rolesDescApprove.tr(),
                  enabled: widget.enabled,
                  errorText: err == 'can_approve_up_to_pct'
                      ? RolesStrings.rolesErrApproveLimit.tr()
                      : null,
                  kind: AppTextFieldKind.number,
                  onChanged: (String v) => widget.onChanged(_with(approve: int.tryParse(v) ?? 0)),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSizes.s12),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppSegmented<bool>(
                label: RolesStrings.rolesTabBranches.tr(),
                help: RolesStrings.rolesInfoBranches.tr(),
                description: RolesStrings.rolesDescBranches.tr(),
                segments: <AppSegment<bool>>[
                  AppSegment<bool>(value: true, label: RolesStrings.rolesBranchesAll.tr()),
                  AppSegment<bool>(value: false, label: RolesStrings.rolesBranchesOnly.tr()),
                ],
                value: widget.limits.branches.isAll,
                onChanged: (bool all) {
                  if (!widget.enabled) {
                    return;
                  }
                  widget.onChanged(
                    _with(
                      branches: all
                          ? const BranchScope.all()
                          : BranchScope.only(<String>[
                              if (widget.branches.isNotEmpty) widget.branches.first.id,
                            ]),
                    ),
                  );
                },
              ),
              if (!widget.limits.branches.isAll)
                for (final BranchEntity b in widget.branches)
                  AppCheckbox(
                    key: ValueKey<String>('branch_${b.id}'),
                    value: widget.limits.branches.covers(b.id),
                    label: b.name,
                    onChanged: widget.enabled
                        ? (bool on) {
                            final List<String> ids = <String>[...?widget.limits.branches.ids];
                            on ? ids.add(b.id) : ids.remove(b.id);
                            widget.onChanged(_with(branches: BranchScope.only(ids)));
                          }
                        : null,
                  ),
              if (err == 'branch_ids')
                Text(
                  RolesStrings.rolesErrNoBranch.tr(),
                  style: context.type.caption.copyWith(color: context.colors.danger),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
