import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_payer_section.dart';
import 'package:synapse/features/settings/presentation/manager/patient_lists_cubits.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_list_scaffold.dart';

/// Settings > Payers: the clinic's list of insurers, companies, syndicates and
/// government schemes. A payer is switched off, never deleted.
class PayersPage extends StatelessWidget {
  const PayersPage({super.key});

  @override
  Widget build(BuildContext context) {
    final PayersAdminCubit cubit = context.read<PayersAdminCubit>();
    final String lang = context.locale.languageCode;
    return BlocBuilder<PayersAdminCubit, StreamState<List<Payer>>>(
      builder: (BuildContext context, StreamState<List<Payer>> state) {
        return SettingsListScaffold<Payer>(
          title: PatientsStrings.payersTitle.tr(),
          icon: AppIcons.wallet,
          state: state,
          emptyTitle: PatientsStrings.payersEmpty.tr(),
          addLabel: PatientsStrings.payersAdd.tr(),
          onAdd: () => _edit(context, cubit, null),
          onRetry: cubit.watch,
          itemsBuilder: (BuildContext context, List<Payer> items, bool writable) {
            return AppSection(
              title: PatientsStrings.payersTitle.tr(),
              help: SettingsStrings.infoPayers.tr(),
              description: SettingsStrings.descPayers.tr(),
              icon: AppIcons.wallet,
              child: Column(
                children: <Widget>[
                  for (final Payer p in items)
                    Padding(
                      key: ValueKey<String>('payer_${p.id}'),
                      padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
                      child: Row(
                        spacing: AppSizes.s12,
                        children: <Widget>[
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  p.nameFor(lang),
                                  style: p.isActive
                                      ? context.type.bodyStrong
                                      : context.type.bodyStrong.copyWith(
                                          color: context.colors.textMuted,
                                        ),
                                ),
                                UseCount(id: p.id, load: cubit.use),
                              ],
                            ),
                          ),
                          AppStatusChip(label: payerKindLabel(p.kind), tone: AppTone.info),
                          if (writable) ...<Widget>[
                            AppSegmented<bool>(
                              key: ValueKey<String>('payer_active_${p.id}'),
                              segments: <AppSegment<bool>>[
                                AppSegment<bool>(value: true, label: PatientsStrings.switchOn.tr()),
                                AppSegment<bool>(
                                  value: false,
                                  label: PatientsStrings.switchOff.tr(),
                                ),
                              ],
                              value: p.isActive,
                              onChanged: (bool on) => _toggle(context, cubit, p, on),
                            ),
                            AppButton(
                              key: ValueKey<String>('payer_edit_${p.id}'),
                              label: PatientsStrings.profileEdit.tr(),
                              variant: AppButtonVariant.ghost,
                              icon: AppIcons.edit,
                              onPressed: () => _edit(context, cubit, p),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _toggle(BuildContext context, PayersAdminCubit cubit, Payer p, bool on) async {
    final Failure? f = await cubit.save(
      SavePayerParams(id: p.id, kind: p.kind, name: p.name, nameI18n: p.nameI18n, isActive: on),
    );
    if (context.mounted && f != null) {
      AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
    }
  }

  Future<void> _edit(BuildContext context, PayersAdminCubit cubit, Payer? p) {
    return showDialog<void>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (_) => _PayerEditDialog(cubit: cubit, payer: p),
    );
  }
}

class _PayerEditDialog extends StatefulWidget {
  const _PayerEditDialog({required this.cubit, required this.payer});
  final PayersAdminCubit cubit;
  final Payer? payer;

  @override
  State<_PayerEditDialog> createState() => _PayerEditDialogState();
}

class _PayerEditDialogState extends State<_PayerEditDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.payer?.name ?? '');
  late final TextEditingController _ar = TextEditingController(
    text: widget.payer?.nameI18n['ar'] ?? '',
  );
  late final TextEditingController _en = TextEditingController(
    text: widget.payer?.nameI18n['en'] ?? '',
  );
  late PayerKind _kind = widget.payer?.kind ?? PayerKind.insurance;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    final Map<String, String> i18n = <String, String>{
      if (_ar.text.trim().isNotEmpty) 'ar': _ar.text.trim(),
      if (_en.text.trim().isNotEmpty) 'en': _en.text.trim(),
    };
    final Failure? f = await widget.cubit.save(
      SavePayerParams(
        id: widget.payer?.id,
        kind: _kind,
        name: _name.text,
        nameI18n: i18n,
        isActive: widget.payer?.isActive ?? true,
      ),
    );
    if (!mounted) return;
    if (f == null) {
      AppToast.show(context, message: PatientsStrings.payerSaved.tr());
      Navigator.of(context).pop();
    } else {
      setState(() {
        _saving = false;
        _error = f.messageKey.tr();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AppDialog(
        title: PatientsStrings.payersTitle.tr(),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppSelect<PayerKind>(
              label: PatientsStrings.payerKindLabel.tr(),
              help: SettingsStrings.infoPayerKind.tr(),
              description: SettingsStrings.descPayerKind.tr(),
              placeholder: PatientsStrings.payerKindLabel.tr(),
              items: PayerKind.values,
              labelOf: payerKindLabel,
              value: _kind,
              onChanged: (PayerKind k) => setState(() => _kind = k),
            ),
            AppTextField(
              controller: _name,
              label: PatientsStrings.payersName.tr(),
              help: SettingsStrings.infoPayerName.tr(),
              description: SettingsStrings.descPayerName.tr(),
              maxLength: 80,
              autofocus: true,
            ),
            AppTextField(controller: _ar, label: PatientsStrings.payersNameAr.tr(), maxLength: 80),
            AppTextField(
              controller: _en,
              label: PatientsStrings.payersNameEn.tr(),
              maxLength: 80,
              ltr: true,
            ),
            if (_error != null)
              Text(_error!, style: context.type.body.copyWith(color: context.colors.danger)),
          ],
        ),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
          ),
          AppButton(
            label: CommonStrings.save.tr(),
            isLoading: _saving,
            onPressed: _saving ? null : _save,
          ),
        ],
      ),
    );
  }
}
