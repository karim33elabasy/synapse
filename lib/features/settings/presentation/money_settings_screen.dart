import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/search/settings_anchor.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_index.dart';
import 'package:synapse/features/settings/presentation/widgets/cash_settings_section.dart';
import 'package:synapse/features/settings/presentation/widgets/clinic_rules_sections.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/payment_methods_section.dart';
import 'package:synapse/features/settings/presentation/widgets/receipts_section.dart';

/// Settings → Money and receipts (specs/005 ui-contract): billing, payment methods, discount limits and
/// corrections, reason lists, and receipts. Each section saves on its own.
class MoneySettingsScreen extends StatelessWidget {
  const MoneySettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<MoneySettingsCubit, MoneySettingsState>(
      listenWhen: (MoneySettingsState a, MoneySettingsState b) => a.saved != b.saved,
      listener: (BuildContext context, MoneySettingsState s) =>
          AppToast.show(context, message: MoneySettingsStrings.saved.tr()),
      builder: (BuildContext context, MoneySettingsState s) {
        final CurrencyCode cur = CurrencyCode.of(s.rules.currency);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('back_to_settings'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: () => context.go(AppRoutes.settings),
              ),
              title: MoneySettingsStrings.title.tr(),
              subtitle: MoneySettingsStrings.intro.tr(),
            ),
            Expanded(
              child: OnlineScope(
                builder: (BuildContext context, bool online) => SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSizes.s16,
                    children: <Widget>[
                      if (!online)
                        Text(
                          MoneySettingsStrings.needsInternet.tr(),
                          style: context.type.body.copyWith(color: context.colors.warning),
                        ),
                      if (s.failure != null)
                        Text(
                          s.failure!.messageKey.tr(),
                          style: context.type.body.copyWith(color: context.colors.danger),
                        ),
                      SettingsAnchor(
                        id: SettingsAnchors.moneyBilling,
                        child: _BillingSection(
                          key: ValueKey<String>('billing_${s.money.hashCode}'),
                          s: s,
                          cur: cur,
                          online: online,
                        ),
                      ),
                      SettingsAnchor(
                        id: SettingsAnchors.moneyMethods,
                        child: PaymentMethodsSection(s: s),
                      ),
                      SettingsAnchor(
                        id: SettingsAnchors.moneyRoles,
                        child: _RolesSection(s: s, online: online),
                      ),
                      SettingsAnchor(
                        id: SettingsAnchors.moneyCash,
                        child: CashSettingsSection(
                          key: ValueKey<String>('cash_${s.cash.hashCode}'),
                          s: s,
                          cur: cur,
                          online: online,
                        ),
                      ),
                      SettingsAnchor(
                        id: SettingsAnchors.moneyReceipts,
                        child: ReceiptsSection(
                          key: ValueKey<String>('receipts_${s.money.hashCode}'),
                          s: s,
                          online: online,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BillingSection extends StatefulWidget {
  const _BillingSection({required this.s, required this.cur, required this.online, super.key});

  final MoneySettingsState s;
  final CurrencyCode cur;
  final bool online;

  @override
  State<_BillingSection> createState() => _BillingSectionState();
}

class _BillingSectionState extends State<_BillingSection> {
  late MoneySettings _m = widget.s.money;

  String _step(int minor) => MoneyFormat.amount(Money(minor, widget.cur));

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    return AppSection(
      title: MoneySettingsStrings.sectionBilling.tr(),
      description: MoneySettingsStrings.descBilling.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSegmented<bool>(
            label: MoneySettingsStrings.feeDue.tr(),
            help: MoneySettingsStrings.infoFeeDue.tr(),
            description: MoneySettingsStrings.descFeeDue.tr(),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: MoneySettingsStrings.feeOnVisit.tr()),
              AppSegment<bool>(value: true, label: MoneySettingsStrings.feeOnArrival.tr()),
            ],
            value: _m.feeDueOnArrival,
            onChanged: (bool v) => setState(() => _m = _m.copyWith(feeDueOnArrival: v)),
          ),
          if (_m.feeDueOnArrival)
            AppCheckbox(
              key: const ValueKey<String>('ask_collect'),
              value: _m.askCollectOnArrival,
              label: MoneySettingsStrings.askCollect.tr(),
              help: MoneySettingsStrings.infoAskCollect.tr(),
              description: MoneySettingsStrings.descAskCollect.tr(),
              onChanged: (bool v) => setState(() => _m = _m.copyWith(askCollectOnArrival: v)),
            ),
          AppCheckbox(
            key: const ValueKey<String>('old_dues_at_checkout'),
            value: _m.oldDuesAtCheckout,
            label: BillingStrings.oldDuesSetting.tr(),
            onChanged: (bool v) => setState(() => _m = _m.copyWith(oldDuesAtCheckout: v)),
          ),
          AppCheckbox(
            key: const ValueKey<String>('print_slip'),
            value: _m.printSlipOnArrival,
            label: MoneySettingsStrings.printSlip.tr(),
            help: MoneySettingsStrings.infoPrintSlip.tr(),
            description: MoneySettingsStrings.descPrintSlip.tr(),
            onChanged: (bool v) => setState(() => _m = _m.copyWith(printSlipOnArrival: v)),
          ),
          AppSegmented<int>(
            label: MoneySettingsStrings.rounding.tr(),
            help: MoneySettingsStrings.infoRounding.tr(),
            segments: <AppSegment<int>>[
              for (final int step in <int>[1, 50, 100, 500])
                AppSegment<int>(value: step, label: _step(step)),
            ],
            value: _m.roundMinor,
            onChanged: (int v) => setState(() => _m = _m.copyWith(roundMinor: v)),
          ),
          Text(MoneySettingsStrings.roundingHint.tr(), style: context.type.caption),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('billing_save'),
              label: MoneySettingsStrings.saveButton.tr(),
              isLoading: widget.s.busy,
              onPressed: widget.online && !widget.s.busy
                  ? () => unawaited(cubit.saveMoney(_m))
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _RolesSection extends StatelessWidget {
  const _RolesSection({required this.s, required this.online});

  final MoneySettingsState s;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    return AppSection(
      title: MoneySettingsStrings.sectionRoles.tr(),
      help: MoneySettingsStrings.infoRoles.tr(),
      description: MoneySettingsStrings.descRoles.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          for (final RoleMoney r in s.roles)
            _RoleCard(
              key: ValueKey<String>('role_${r.key}_${r.maxDiscountPct}_${r.permissions.length}'),
              role: r,
              online: online,
              busy: s.busy,
            ),
          ReasonListEditor(
            key: ValueKey<String>(
              'discount_${s.rules.discountReasons.map((r) => r.toMap()).toList()}',
            ),
            title: MoneySettingsStrings.reasonsDiscount.tr(),
            help: MoneySettingsStrings.infoReasonsDiscount.tr(),
            description: MoneySettingsStrings.descReasonsDiscount.tr(),
            list: 'discount',
            initial: s.rules.discountReasons,
            onSave: (List<Reason> l) => cubit.saveReasons('discount', l),
          ),
          ReasonListEditor(
            key: ValueKey<String>('void_${s.rules.voidReasons.map((r) => r.toMap()).toList()}'),
            title: MoneySettingsStrings.reasonsVoid.tr(),
            help: MoneySettingsStrings.infoReasonsVoid.tr(),
            description: MoneySettingsStrings.descReasonsVoid.tr(),
            list: 'void',
            initial: s.rules.voidReasons,
            onSave: (List<Reason> l) => cubit.saveReasons('void', l),
          ),
          ReasonListEditor(
            key: ValueKey<String>('refund_${s.rules.refundReasons.map((r) => r.toMap()).toList()}'),
            title: MoneySettingsStrings.reasonsRefund.tr(),
            help: MoneySettingsStrings.infoReasonsRefund.tr(),
            description: MoneySettingsStrings.descReasonsRefund.tr(),
            list: 'refund',
            initial: s.rules.refundReasons,
            onSave: (List<Reason> l) => cubit.saveReasons('refund', l),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatefulWidget {
  const _RoleCard({required this.role, required this.online, required this.busy, super.key});

  final RoleMoney role;
  final bool online;
  final bool busy;

  @override
  State<_RoleCard> createState() => _RoleCardState();
}

class _RoleCardState extends State<_RoleCard> {
  late final Set<String> _perms = <String>{...widget.role.permissions};
  late final TextEditingController _limit = TextEditingController(
    text: widget.role.maxDiscountPct?.toString() ?? '',
  );

  @override
  void dispose() {
    _limit.dispose();
    super.dispose();
  }

  Widget _perm(String key, String label, String help, String description) => AppCheckbox(
    key: ValueKey<String>('perm_${widget.role.key}_$key'),
    value: _perms.contains(key),
    // The owner always keeps the right to decide items in To review.
    onChanged: widget.role.key == 'owner' && key == 'billing.review'
        ? null
        : (bool v) => setState(() => v ? _perms.add(key) : _perms.remove(key)),
    label: label,
    help: help,
    description: description,
  );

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
          _perm(
            'visits.record',
            MoneySettingsStrings.permVisits.tr(),
            MoneySettingsStrings.infoPermVisits.tr(),
            MoneySettingsStrings.descPermVisits.tr(),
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
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: ValueKey<String>('role_save_${widget.role.key}'),
              label: MoneySettingsStrings.saveButton.tr(),
              isLoading: widget.busy,
              onPressed: widget.online && !widget.busy
                  ? () {
                      final String t = _limit.text.trim();
                      final int? pct = int.tryParse(t);
                      unawaited(
                        cubit.saveRoleMoney(widget.role.roleId, <String, Object?>{
                          for (final String k in <String>[
                            'visits.record',
                            'billing.collect',
                            'billing.void',
                            'billing.refund',
                            'billing.review',
                          ])
                            k: _perms.contains(k),
                          'max_discount_pct': t.isEmpty
                              ? null
                              : (pct ?? widget.role.maxDiscountPct),
                        }),
                      );
                    }
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
