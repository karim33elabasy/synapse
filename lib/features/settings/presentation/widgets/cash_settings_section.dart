import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/region/denominations.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';

/// Settings → Money and receipts → Cash day (specs/006 research R9): every regional choice is data the owner sets.
class CashSettingsSection extends StatefulWidget {
  const CashSettingsSection({required this.s, required this.cur, required this.online, super.key});

  final MoneySettingsState s;
  final CurrencyCode cur;
  final bool online;

  @override
  State<CashSettingsSection> createState() => _CashSettingsSectionState();
}

class _CashSettingsSectionState extends State<CashSettingsSection> {
  late CashSettings _c = widget.s.cash;

  String _fmt(int minor) => MoneyFormat.amount(Money(minor, widget.cur));

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final String lang = context.locale.languageCode;
    final List<int> notes = Denominations.forCurrency(widget.cur.code);
    return AppSection(
      title: CashStrings.setTitle.tr(),
      description: CashStrings.descSettings.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppMoneyField(
            key: const ValueKey<String>('cash_threshold'),
            currency: widget.cur,
            label: CashStrings.setThreshold.tr(),
            help: CashStrings.infoThreshold.tr(),
            description: CashStrings.descThreshold.tr(),
            initial: Money(_c.differenceThresholdMinor, widget.cur),
            onChanged: (Money? m) {
              if (m != null) {
                _c = _c.copyWith(differenceThresholdMinor: m.minor);
              }
            },
          ),
          AppCheckbox(
            key: const ValueKey<String>('cash_require_day'),
            value: _c.requireOpenDay,
            label: CashStrings.setRequireDay.tr(),
            help: CashStrings.infoRequireDay.tr(),
            description: CashStrings.descRequireDay.tr(),
            onChanged: (bool v) => setState(() => _c = _c.copyWith(requireOpenDay: v)),
          ),
          AppSegmented<int>(
            label: CashStrings.setDayHour.tr(),
            help: CashStrings.infoDayHour.tr(),
            description: CashStrings.descDayHour.tr(),
            segments: <AppSegment<int>>[
              for (int h = 0; h <= 6; h++) AppSegment<int>(value: h, label: '$h'),
            ],
            value: _c.dayChangeHour,
            onChanged: (int v) => setState(() => _c = _c.copyWith(dayChangeHour: v)),
          ),
          AppMoneyField(
            key: const ValueKey<String>('cash_float'),
            currency: widget.cur,
            label: CashStrings.setFloat.tr(),
            help: CashStrings.infoFloat.tr(),
            description: CashStrings.descFloat.tr(),
            initial: _c.floatMinor == null ? null : Money(_c.floatMinor!, widget.cur),
            onChanged: (Money? m) {
              _c = m == null ? _c.copyWith(clearFloat: true) : _c.copyWith(floatMinor: m.minor);
            },
          ),
          AppCheckbox(
            value: _c.countHelper,
            label: CashStrings.setHelper.tr(),
            help: CashStrings.infoHelper.tr(),
            description: CashStrings.descHelper.tr(),
            onChanged: (bool v) => setState(() => _c = _c.copyWith(countHelper: v)),
          ),
          if (_c.countHelper) ...<Widget>[
            AppInfoLabel(
              label: CashStrings.setHidden.tr(),
              help: CashStrings.infoHidden.tr(),
              description: CashStrings.descHidden.tr(),
            ),
            Wrap(
              spacing: AppSizes.s16,
              children: <Widget>[
                for (final int d in notes)
                  SizedBox(
                    width: 140,
                    child: AppCheckbox(
                      value: _c.hiddenDenominations.contains(d),
                      label: _fmt(d),
                      onChanged: (bool v) => setState(() {
                        final List<int> next = <int>[..._c.hiddenDenominations]..remove(d);
                        if (v) {
                          next.add(d);
                        }
                        _c = _c.copyWith(hiddenDenominations: next);
                      }),
                    ),
                  ),
              ],
            ),
          ],
          AppCheckbox(
            value: _c.printClosing,
            label: CashStrings.setPrintClosing.tr(),
            help: CashStrings.infoPrintClosing.tr(),
            description: CashStrings.descPrintClosing.tr(),
            onChanged: (bool v) => setState(() => _c = _c.copyWith(printClosing: v)),
          ),
          AppInfoLabel(
            label: CashStrings.setCheckMethods.tr(),
            help: CashStrings.infoCheckMethods.tr(),
            description: CashStrings.descCheckMethods.tr(),
          ),
          Wrap(
            spacing: AppSizes.s16,
            children: <Widget>[
              for (final String k in <String>['card', 'transfer', 'wallet'])
                SizedBox(
                  width: 180,
                  child: AppCheckbox(
                    value: _c.checkMethods.contains(k),
                    label: kindLabel(k),
                    onChanged: (bool v) => setState(() {
                      final List<String> next = <String>[..._c.checkMethods]..remove(k);
                      if (v) {
                        next.add(k);
                      }
                      _c = _c.copyWith(checkMethods: next);
                    }),
                  ),
                ),
            ],
          ),
          AppSegmented<String>(
            label: CashStrings.setHome.tr(),
            help: CashStrings.infoHome.tr(),
            description: CashStrings.descHome.tr(),
            segments: <AppSegment<String>>[
              AppSegment<String>(value: 'receptionists', label: CashStrings.setHomeReception.tr()),
              AppSegment<String>(value: 'everyone', label: CashStrings.setHomeEveryone.tr()),
            ],
            value: _c.todayHome,
            onChanged: (String v) => setState(() => _c = _c.copyWith(todayHome: v)),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('cash_days_link'),
              label: CashStrings.daysTitle.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => context.go(AppRoutes.cashDays),
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('cash_save'),
              label: CashStrings.setSave.tr(),
              isLoading: widget.s.busy,
              onPressed: widget.online && !widget.s.busy
                  ? () => unawaited(cubit.saveCash(_c))
                  : null,
            ),
          ),
          const Divider(),
          Row(
            children: <Widget>[
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppInfoLabel(
                    label: CashStrings.setDestinations.tr(),
                    help: CashStrings.infoDestinations.tr(),
                    description: CashStrings.descDestinations.tr(),
                    style: context.type.subtitle.copyWith(color: context.colors.textPrimary),
                  ),
                ),
              ),
              AppButton(
                key: const ValueKey<String>('dest_add'),
                label: CashStrings.setAddDestination.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => _editDestination(context, null),
              ),
            ],
          ),
          for (final CashAccount a in widget.s.accounts)
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        '${accountLabel(a, lang)} · ${accountLabel(CashAccount(id: '', kind: a.kind, nameAr: '', nameEn: '', deviceId: null, isActive: true), lang)}',
                        style: context.type.body.copyWith(color: context.colors.textPrimary),
                      ),
                      if (a.isGenericSeed)
                        Text(
                          CashStrings.setDestRename.tr(),
                          key: ValueKey<String>('dest_rename_hint_${a.id}'),
                          style: context.type.caption.copyWith(color: context.colors.warning),
                        ),
                    ],
                  ),
                ),
                if (widget.online && a.kind != CashAccountKind.drawer)
                  AppButton(
                    key: ValueKey<String>('dest_rename_${a.id}'),
                    label: CashStrings.setDestRenameButton.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => _editDestination(context, a),
                  ),
                AppCheckbox(
                  value: a.isActive,
                  label: CashStrings.setDestActive.tr(),
                  onChanged: widget.online
                      ? (bool v) => unawaited(
                          cubit.saveDestination(
                            SaveAccountParams(
                              id: a.id,
                              kind: a.kind.value,
                              nameAr: a.nameAr,
                              nameEn: a.nameEn,
                              isActive: v,
                            ),
                          ),
                        )
                      : null,
                ),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _editDestination(BuildContext context, CashAccount? existing) async {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final SaveAccountParams? p = await showDialog<SaveAccountParams>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (_) => CashAccountDialog(existing: existing),
    );
    if (p != null) {
      await cubit.saveDestination(p);
    }
  }
}

/// Adds a money account (bank, safe, owner, wallet). Pops the [SaveAccountParams] to save.
class CashAccountDialog extends StatefulWidget {
  const CashAccountDialog({this.initialKind = 'bank', this.existing, super.key});

  /// An account being renamed (QA2 F12): its names fill the fields and the same account is saved.
  final CashAccount? existing;

  /// The kind chosen when the dialog opens (the recommended one for a payment method).
  final String initialKind;

  @override
  State<CashAccountDialog> createState() => _CashAccountDialogState();
}

class _CashAccountDialogState extends State<CashAccountDialog> {
  late String _kind = widget.existing?.kind.value ?? widget.initialKind;
  late String _ar = widget.existing?.nameAr ?? '';
  late String _en = widget.existing?.nameEn ?? '';
  late final TextEditingController _arCtl = TextEditingController(text: _ar);
  late final TextEditingController _enCtl = TextEditingController(text: _en);

  @override
  void dispose() {
    _arCtl.dispose();
    _enCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title:
          (widget.existing == null ? CashStrings.setAddDestination : CashStrings.setDestRenameTitle)
              .tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSegmented<String>(
            label: CashStrings.setDestKind.tr(),
            help: CashStrings.infoDestKind.tr(),
            description: CashStrings.descDestKind.tr(),
            segments: <AppSegment<String>>[
              AppSegment<String>(value: 'bank', label: CashStrings.accountBank.tr()),
              AppSegment<String>(value: 'safe', label: CashStrings.accountSafe.tr()),
              AppSegment<String>(value: 'owner', label: CashStrings.accountOwner.tr()),
              AppSegment<String>(value: 'wallet', label: CashStrings.accountWallet.tr()),
            ],
            value: _kind,
            onChanged: (String v) => setState(() => _kind = v),
          ),
          AppTextField(
            key: const ValueKey<String>('dest_name_ar'),
            controller: _arCtl,
            label: CashStrings.setDestNameAr.tr(),
            help: CashStrings.infoDestName.tr(),
            description: CashStrings.descDestName.tr(),
            autofocus: true,
            onChanged: (String v) => setState(() => _ar = v),
          ),
          AppTextField(
            key: const ValueKey<String>('dest_name_en'),
            controller: _enCtl,
            label: CashStrings.setDestNameEn.tr(),
            help: CashStrings.infoDestName.tr(),
            description: CashStrings.descDestName.tr(),
            onChanged: (String v) => setState(() => _en = v),
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('dest_save'),
          label: CashStrings.setSave.tr(),
          onPressed: (_ar.trim().isEmpty && _en.trim().isEmpty)
              ? null
              : () => Navigator.of(context).pop(
                  SaveAccountParams(
                    id: widget.existing?.id,
                    kind: _kind,
                    nameAr: _ar,
                    nameEn: _en,
                    isActive: widget.existing?.isActive ?? true,
                  ),
                ),
        ),
      ],
    );
  }
}
