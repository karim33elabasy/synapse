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
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/settings/presentation/manager/patient_lists_cubits.dart';
import 'package:synapse/features/settings/presentation/widgets/settings_list_scaffold.dart';

/// Settings > Patient flags: the short tags a clinic puts on patients ("VIP", "Anxious"...).
/// Eight colours, drag to reorder, switch off instead of delete.
class FlagsPage extends StatelessWidget {
  const FlagsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final FlagsAdminCubit cubit = context.read<FlagsAdminCubit>();
    final String lang = context.locale.languageCode;
    return BlocBuilder<FlagsAdminCubit, StreamState<List<PatientFlag>>>(
      builder: (BuildContext context, StreamState<List<PatientFlag>> state) {
        return SettingsListScaffold<PatientFlag>(
          title: PatientsStrings.flagsSettingsTitle.tr(),
          icon: AppIcons.pulse,
          state: state,
          emptyTitle: PatientsStrings.flagsEmpty.tr(),
          addLabel: PatientsStrings.flagsAdd.tr(),
          onAdd: () => _edit(context, cubit, null, state),
          onRetry: cubit.watch,
          itemsBuilder: (BuildContext context, List<PatientFlag> items, bool writable) {
            return AppSection(
              title: PatientsStrings.flagsSettingsTitle.tr(),
              help: SettingsStrings.infoFlags.tr(),
              description: SettingsStrings.descFlags.tr(),
              icon: AppIcons.pulse,
              child: ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: items.length,
                onReorderItem: (int from, int to) async {
                  if (!writable) return;
                  final Failure? f = await cubit.reorder(items, from, to);
                  if (context.mounted && f != null) {
                    AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
                  }
                },
                itemBuilder: (BuildContext context, int i) {
                  final PatientFlag f = items[i];
                  return Padding(
                    key: ValueKey<String>('flag_${f.id}'),
                    padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s4),
                    child: Row(
                      spacing: AppSizes.s8,
                      children: <Widget>[
                        if (writable)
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
                        AppStatusChip(label: f.nameFor(lang), tagIndex: f.colorIndex),
                        Expanded(
                          child: UseCount(id: f.id, load: cubit.use),
                        ),
                        if (writable) ...<Widget>[
                          AppSegmented<bool>(
                            key: ValueKey<String>('flag_active_${f.id}'),
                            segments: <AppSegment<bool>>[
                              AppSegment<bool>(value: true, label: PatientsStrings.switchOn.tr()),
                              AppSegment<bool>(value: false, label: PatientsStrings.switchOff.tr()),
                            ],
                            value: f.isActive,
                            onChanged: (bool on) async {
                              final Failure? e = await cubit.save(
                                SaveFlagParams(
                                  id: f.id,
                                  name: f.name,
                                  nameI18n: f.nameI18n,
                                  colorIndex: f.colorIndex,
                                  isActive: on,
                                  sort: f.sort,
                                ),
                              );
                              if (context.mounted && e != null) {
                                AppToast.show(
                                  context,
                                  message: e.messageKey.tr(),
                                  tone: AppTone.danger,
                                );
                              }
                            },
                          ),
                          AppButton(
                            key: ValueKey<String>('flag_edit_${f.id}'),
                            label: PatientsStrings.profileEdit.tr(),
                            variant: AppButtonVariant.ghost,
                            icon: AppIcons.edit,
                            onPressed: () => _edit(context, cubit, f, state),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _edit(
    BuildContext context,
    FlagsAdminCubit cubit,
    PatientFlag? f,
    StreamState<List<PatientFlag>> state,
  ) {
    final int next = state is SuccessStreamState<List<PatientFlag>> ? state.data.length : 0;
    return showDialog<void>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (_) => _FlagEditDialog(cubit: cubit, flag: f, nextSort: next),
    );
  }
}

class _FlagEditDialog extends StatefulWidget {
  const _FlagEditDialog({required this.cubit, required this.flag, required this.nextSort});
  final FlagsAdminCubit cubit;
  final PatientFlag? flag;
  final int nextSort;

  @override
  State<_FlagEditDialog> createState() => _FlagEditDialogState();
}

class _FlagEditDialogState extends State<_FlagEditDialog> {
  late final TextEditingController _name = TextEditingController(text: widget.flag?.name ?? '');
  late final TextEditingController _ar = TextEditingController(
    text: widget.flag?.nameI18n['ar'] ?? '',
  );
  late final TextEditingController _en = TextEditingController(
    text: widget.flag?.nameI18n['en'] ?? '',
  );
  late int _colour = widget.flag?.colorIndex ?? 0;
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
      SaveFlagParams(
        id: widget.flag?.id,
        name: _name.text,
        nameI18n: i18n,
        colorIndex: _colour,
        isActive: widget.flag?.isActive ?? true,
        sort: widget.flag?.sort ?? widget.nextSort,
      ),
    );
    if (!mounted) return;
    if (f == null) {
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
        title: PatientsStrings.flagsSettingsTitle.tr(),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppTextField(
              controller: _name,
              label: PatientsStrings.payersName.tr(),
              help: SettingsStrings.infoFlagName.tr(),
              description: SettingsStrings.descFlagName.tr(),
              maxLength: 30,
              autofocus: true,
            ),
            AppTextField(controller: _ar, label: PatientsStrings.payersNameAr.tr(), maxLength: 30),
            AppTextField(
              controller: _en,
              label: PatientsStrings.payersNameEn.tr(),
              maxLength: 30,
              ltr: true,
            ),
            AppInfoLabel(
              label: PatientsStrings.flagsColour.tr(),
              help: SettingsStrings.infoFlagColour.tr(),
              description: SettingsStrings.descFlagColour.tr(),
              style: context.type.bodyStrong,
            ),
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (int i = 0; i < 8; i++)
                  InkWell(
                    key: ValueKey<String>('flag_colour_$i'),
                    borderRadius: BorderRadius.circular(AppSizes.s8),
                    onTap: () => setState(() => _colour = i),
                    child: Container(
                      padding: const EdgeInsets.all(AppSizes.s4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppSizes.s8),
                        border: Border.all(
                          color: _colour == i ? context.colors.primary : context.colors.border,
                          width: 2,
                        ),
                      ),
                      child: AppStatusChip(
                        label: _name.text.trim().isEmpty ? '${i + 1}' : _name.text.trim(),
                        tagIndex: i,
                      ),
                    ),
                  ),
              ],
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
