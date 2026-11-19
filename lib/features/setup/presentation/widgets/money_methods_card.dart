import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/presentation/method_label.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/method_destination_field.dart';
import 'package:synapse/features/settings/presentation/widgets/payment_methods_section.dart';
import 'package:synapse/features/setup/domain/rules/payment_presets.dart';

/// One line of the money page: a suggestion of the clinic's country and/or a method it already has.
class _MethodLine {
  const _MethodLine({this.preset, this.method});

  final PaymentPreset? preset;
  final PaymentMethodEntity? method;

  String get code => method?.code ?? preset!.code;
  bool get isCash => method?.kind == PaymentMethodKind.cash || (preset?.isCash ?? false);
  bool get ticked => isCash || (method?.isActive ?? false);

  String label(String lang) {
    final PaymentMethodEntity? m = method;
    if (m != null && m.nameFor(lang) != null) {
      return m.nameFor(lang)!;
    }
    return preset?.nameFor(lang) ?? methodLabel(m!, lang);
  }
}

/// "How do patients pay you?" on the setup guide's money page (specs/012 US7, T056): the country's
/// usual methods with Cash always ticked, every other method the clinic has, the account each non-cash
/// one pays into, the cash drawer line, and "Add another".
class MoneyMethodsCard extends StatelessWidget {
  const MoneyMethodsCard({required this.s, required this.reviewMode, super.key});

  final MoneySettingsState s;

  /// After the guide is finished: saved values only, no introduction.
  final bool reviewMode;

  List<_MethodLine> _lines() {
    final List<PaymentPreset> presets = PaymentPresets.forCountry(s.rules.country);
    final Map<String, PaymentMethodEntity> byCode = <String, PaymentMethodEntity>{
      for (final PaymentMethodEntity m in s.methods) m.code: m,
    };
    final Set<String> presetCodes = <String>{for (final PaymentPreset p in presets) p.code};
    return <_MethodLine>[
      for (final PaymentPreset p in presets) _MethodLine(preset: p, method: byCode[p.code]),
      // Every other method the clinic has (turned off ones too, so they can be ticked again).
      for (final PaymentMethodEntity m in s.methods)
        if (!presetCodes.contains(m.code)) _MethodLine(method: m),
    ];
  }

  Future<void> _tick(MoneySettingsCubit cubit, _MethodLine l, String lang, bool on) {
    final PaymentMethodEntity? m = l.method;
    if (m != null) {
      return cubit.saveMethodRow(
        SaveMethodParams(
          id: m.id,
          kind: m.kind.name,
          nameAr: m.nameAr,
          nameEn: m.nameEn,
          needsReference: m.needsReference,
          isActive: on,
        ),
      );
    }
    final PaymentPreset p = l.preset!;
    return cubit.saveMethodRow(
      SaveMethodParams(
        code: p.code,
        kind: p.kind,
        nameAr: p.nameAr,
        nameEn: p.nameEn,
        needsReference: p.needsReference,
        isActive: on,
      ),
    );
  }

  Future<void> _addAnother(BuildContext context, MoneySettingsCubit cubit) async {
    final SaveMethodParams? p = await showDialog<SaveMethodParams>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (_) => const PaymentMethodDialog(method: null),
    );
    if (p != null) {
      await cubit.saveMethodRow(p);
    }
  }

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final String lang = context.locale.languageCode;
    return AppSection(
      title: MoneySettingsStrings.methodsQuestion.tr(),
      description: reviewMode ? null : MoneySettingsStrings.methodsQuestionDesc.tr(),
      action: AppButton(
        key: const ValueKey<String>('money_page_add_method'),
        label: MoneySettingsStrings.addAnother.tr(),
        variant: AppButtonVariant.soft,
        onPressed: s.busy ? null : () => unawaited(_addAnother(context, cubit)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          for (final _MethodLine l in _lines())
            Column(
              key: ValueKey<String>('money_page_method_${l.code}'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s4,
              children: <Widget>[
                AppCheckbox(
                  key: ValueKey<String>('money_page_tick_${l.code}'),
                  value: l.ticked,
                  label: l.label(lang),
                  description: l.isCash ? MoneySettingsStrings.cashAlwaysOn.tr() : null,
                  onChanged: l.isCash || s.busy
                      ? null
                      : (bool v) => unawaited(_tick(cubit, l, lang, v)),
                ),
                if (l.isCash)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: AppSizes.s32),
                    child: Text(
                      MoneySettingsStrings.cashLine.tr(),
                      style: context.type.caption.copyWith(color: context.colors.textSecondary),
                    ),
                  )
                else if (l.ticked && l.method != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: AppSizes.s32),
                    child: MethodDestinationField(
                      method: l.method!,
                      accounts: s.accounts,
                      recommendedKind: l.preset?.destKind,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
