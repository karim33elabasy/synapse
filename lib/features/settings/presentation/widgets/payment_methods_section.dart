import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/params/billing_params.dart';
import 'package:synapse/features/billing/presentation/method_label.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/method_destination_field.dart';

/// Settings → Money and receipts: the payment methods in order, each non-cash one with "Where does
/// this money go?" (specs/012 US7), and the cash line.
class PaymentMethodsSection extends StatelessWidget {
  const PaymentMethodsSection({required this.s, super.key});

  final MoneySettingsState s;

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final String lang = context.locale.languageCode;
    final List<PaymentMethodEntity> methods = s.methods;
    return AppSection(
      title: MoneySettingsStrings.sectionMethods.tr(),
      help: MoneySettingsStrings.infoMethods.tr(),
      description: MoneySettingsStrings.descMethods.tr(),
      action: AppButton(
        key: const ValueKey<String>('method_add'),
        label: MoneySettingsStrings.addMethod.tr(),
        variant: AppButtonVariant.soft,
        onPressed: () => _edit(context, cubit, null),
      ),
      child: ReorderableListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        buildDefaultDragHandles: false,
        itemCount: methods.length,
        onReorderItem: (int from, int to) {
          final List<String> ids = <String>[for (final PaymentMethodEntity m in methods) m.id];
          ids.insert(to, ids.removeAt(from));
          unawaited(cubit.reorder(ids));
        },
        itemBuilder: (BuildContext context, int i) {
          final PaymentMethodEntity m = methods[i];
          return Padding(
            key: ValueKey<String>('method_${m.id}'),
            padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s4,
              children: <Widget>[
                Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    ReorderableDragStartListener(
                      index: i,
                      child: MouseRegion(
                        cursor: SystemMouseCursors.grab,
                        child: Padding(
                          padding: const EdgeInsets.all(AppSizes.s4),
                          child: Icon(
                            AppIcons.dragHandle,
                            size: 18,
                            color: context.colors.textMuted,
                          ),
                        ),
                      ),
                    ),
                    Expanded(child: Text(methodLabel(m, lang), style: context.type.body)),
                    if (!m.isActive)
                      AppStatusChip(
                        label: MoneySettingsStrings.methodOff.tr(),
                        tone: AppTone.neutral,
                      ),
                    AppButton(
                      key: ValueKey<String>('method_edit_${m.code}'),
                      label: CommonStrings.back.tr().isEmpty
                          ? ''
                          : MoneySettingsStrings.methodKind.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => _edit(context, cubit, m),
                    ),
                  ],
                ),
                if (m.kind == PaymentMethodKind.cash)
                  Text(
                    MoneySettingsStrings.cashLine.tr(),
                    style: context.type.caption.copyWith(color: context.colors.textSecondary),
                  )
                else if (m.isActive)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: AppSizes.s32),
                    child: MethodDestinationField(method: m, accounts: s.accounts),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _edit(BuildContext context, MoneySettingsCubit cubit, PaymentMethodEntity? m) async {
    final SaveMethodParams? p = await showDialog<SaveMethodParams>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (_) => PaymentMethodDialog(method: m),
    );
    if (p != null) {
      await cubit.saveMethodRow(p);
    }
  }
}

/// Adds or edits a payment method: names, kind (custom methods only), reference and on/off. Pops the
/// [SaveMethodParams] to save.
class PaymentMethodDialog extends StatefulWidget {
  const PaymentMethodDialog({required this.method, super.key});

  final PaymentMethodEntity? method;

  @override
  State<PaymentMethodDialog> createState() => _PaymentMethodDialogState();
}

class _PaymentMethodDialogState extends State<PaymentMethodDialog> {
  late final TextEditingController _ar = TextEditingController(text: widget.method?.nameAr ?? '');
  late final TextEditingController _en = TextEditingController(text: widget.method?.nameEn ?? '');
  late String _kind = widget.method?.kind.name ?? 'wallet';
  late bool _needsRef = widget.method?.needsReference ?? false;
  late bool _active = widget.method?.isActive ?? true;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  String _kindLabel(PaymentMethodKind k) => switch (k) {
    PaymentMethodKind.cash => MoneySettingsStrings.kindCash,
    PaymentMethodKind.card => MoneySettingsStrings.kindCard,
    PaymentMethodKind.transfer => MoneySettingsStrings.kindTransfer,
    PaymentMethodKind.wallet => MoneySettingsStrings.kindWallet,
    PaymentMethodKind.other => MoneySettingsStrings.kindOther,
  }.tr();

  @override
  Widget build(BuildContext context) {
    final bool system = widget.method?.isSystem ?? false;
    return AppDialog(
      title: widget.method == null
          ? MoneySettingsStrings.addMethod.tr()
          : methodLabel(widget.method!, context.locale.languageCode),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('method_name_ar'),
            controller: _ar,
            label: MoneySettingsStrings.methodNameAr.tr(),
            help: MoneySettingsStrings.infoMethodName.tr(),
            description: MoneySettingsStrings.descMethodName.tr(),
            autofocus: true,
          ),
          AppTextField(
            key: const ValueKey<String>('method_name_en'),
            controller: _en,
            label: MoneySettingsStrings.methodNameEn.tr(),
            help: MoneySettingsStrings.infoMethodName.tr(),
            description: MoneySettingsStrings.descMethodName.tr(),
            ltr: true,
          ),
          if (!system)
            AppSegmented<String>(
              label: MoneySettingsStrings.methodKind.tr(),
              help: MoneySettingsStrings.infoMethodKind.tr(),
              description: MoneySettingsStrings.descMethodKind.tr(),
              segments: <AppSegment<String>>[
                for (final PaymentMethodKind k in PaymentMethodKind.values)
                  AppSegment<String>(value: k.name, label: _kindLabel(k)),
              ],
              value: _kind,
              onChanged: (String v) => setState(() => _kind = v),
            ),
          AppCheckbox(
            value: _needsRef,
            label: MoneySettingsStrings.needsRef.tr(),
            help: MoneySettingsStrings.infoNeedsRef.tr(),
            description: MoneySettingsStrings.descNeedsRef.tr(),
            onChanged: (bool v) => setState(() => _needsRef = v),
          ),
          AppCheckbox(
            value: _active,
            label: MoneySettingsStrings.methodActive.tr(),
            help: MoneySettingsStrings.infoMethodActive.tr(),
            description: MoneySettingsStrings.descMethodActive.tr(),
            onChanged: (bool v) => setState(() => _active = v),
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
          key: const ValueKey<String>('method_save'),
          label: MoneySettingsStrings.saveButton.tr(),
          onPressed: () => Navigator.of(context).pop(
            SaveMethodParams(
              id: widget.method?.id,
              kind: widget.method?.kind.name ?? _kind,
              nameAr: _ar.text,
              nameEn: _en.text,
              needsReference: _needsRef,
              isActive: _active,
            ),
          ),
        ),
      ],
    );
  }
}
