import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/features/expenses/presentation/manager/expense_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/clinic_rules_sections.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// "Record VAT on expenses" and the reasons to reverse an expense (specs/014 T024, R11). Saved with
/// `set_clinic_rules`, so they need the internet and `settings.clinic`, like the other money options.
class OptionsSection extends StatelessWidget {
  const OptionsSection({required this.canEdit, super.key});

  /// `settings.clinic`: the server refuses the change without it.
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ExpenseSettingsCubit, ExpenseSettingsState>(
      buildWhen: (ExpenseSettingsState a, ExpenseSettingsState b) =>
          a.recordVat != b.recordVat || a.rules != b.rules || a.busy != b.busy,
      builder: (BuildContext context, ExpenseSettingsState s) => AppSection(
        title: ExpenseStrings.settingsOptions.tr(),
        description: ExpenseStrings.settingsOptionsDesc.tr(),
        child: canEdit
            ? OnlineScope(
                builder: (BuildContext context, bool online) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s16,
                  children: <Widget>[
                    if (!online)
                      Text(
                        ExpenseStrings.settingsNeedsInternet.tr(),
                        style: context.type.body.copyWith(color: context.colors.warning),
                      ),
                    _VatOption(
                      key: ValueKey<String>('expense_vat_${s.recordVat}'),
                      initial: s.recordVat,
                      enabled: online && !s.busy,
                    ),
                    ReasonListEditor(
                      key: ValueKey<String>(
                        'expense_reverse_${s.rules.expenseReverseReasons.map((Reason r) => r.toMap()).toList()}',
                      ),
                      title: ExpenseStrings.settingsReasons.tr(),
                      help: ExpenseStrings.settingsReasonsHelp.tr(),
                      description: ExpenseStrings.settingsReasonsDesc.tr(),
                      list: 'expense_reverse',
                      initial: s.rules.expenseReverseReasons,
                      onSave: context.read<ExpenseSettingsCubit>().saveReasons,
                    ),
                  ],
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Text(
                    (s.recordVat ? ExpenseStrings.settingsVatOn : ExpenseStrings.settingsVatOff)
                        .tr(),
                    style: context.type.body,
                  ),
                  Text(
                    ExpenseStrings.settingsOptionsClinicOnly.tr(),
                    style: context.type.caption.copyWith(color: context.colors.textMuted),
                  ),
                ],
              ),
      ),
    );
  }
}

class _VatOption extends StatefulWidget {
  const _VatOption({required this.initial, required this.enabled, super.key});

  final bool initial;
  final bool enabled;

  @override
  State<_VatOption> createState() => _VatOptionState();
}

class _VatOptionState extends State<_VatOption> {
  late bool _on = widget.initial;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSizes.s8,
    children: <Widget>[
      AppCheckbox(
        key: const ValueKey<String>('expense_record_vat'),
        value: _on,
        label: ExpenseStrings.settingsRecordVat.tr(),
        help: ExpenseStrings.settingsRecordVatHelp.tr(),
        description: ExpenseStrings.settingsRecordVatDesc.tr(),
        onChanged: (bool v) => setState(() => _on = v),
      ),
      Align(
        alignment: AlignmentDirectional.centerEnd,
        child: AppButton(
          key: const ValueKey<String>('expense_options_save'),
          label: ExpenseStrings.settingsSaveOptions.tr(),
          disabledReason: widget.enabled ? null : ExpenseStrings.settingsNeedsInternet.tr(),
          onPressed: widget.enabled && _on != widget.initial
              ? () => unawaited(context.read<ExpenseSettingsCubit>().saveRecordVat(_on))
              : null,
        ),
      ),
    ],
  );
}
