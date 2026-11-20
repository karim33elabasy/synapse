import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/presentation/item_cost_field.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';

/// Saves the clinic price of a just-saved service (null clears nothing: no price given).
typedef SaveServicePrice = Future<void> Function(String itemId, Money price);

/// New service or change of one (specs/003 T080, simplified in the services redesign): name,
/// specialty, length and price first; the other-language name, type and code under "More details".
/// A name already used in the specialty asks first.
Future<void> showServiceSheet(
  BuildContext context, {
  required List<DepartmentEntity> departments,
  required String languageCode,
  required CurrentMember? member,
  required ManageCatalogCubit Function() createCubit,
  ServiceEntity? existing,
  String? departmentId,
  CurrencyCode? currency,
  SaveServicePrice? savePrice,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<ManageCatalogCubit>(
        create: (_) => createCubit(),
        child: _ServiceForm(
          departments: departments,
          languageCode: languageCode,
          member: member,
          existing: existing,
          departmentId: departmentId,
          currency: currency,
          savePrice: savePrice,
          createCubit: createCubit,
          onClose: () => Navigator.of(sheet).pop(),
        ),
      );
    },
  );
}

/// A small dialog for a new specialty, or to rename one: its name in both languages. Returns the
/// specialty's id when saved. It always works on its own cubit, so saving it never closes or
/// shuts down the sheet that opened it.
Future<String?> showSpecialtyDialog(
  BuildContext context, {
  required CurrentMember? member,
  required ManageCatalogCubit Function() createCubit,
  required String languageCode,
  DepartmentEntity? existing,
}) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => BlocProvider<ManageCatalogCubit>(
      create: (_) => createCubit(),
      child: _SpecialtyForm(languageCode: languageCode, member: member, existing: existing),
    ),
  );
}

const List<int> _lengths = <int>[15, 20, 30, 45, 60];

class _ServiceForm extends StatefulWidget {
  const _ServiceForm({
    required this.departments,
    required this.languageCode,
    required this.member,
    required this.onClose,
    required this.createCubit,
    this.existing,
    this.departmentId,
    this.currency,
    this.savePrice,
  });

  final List<DepartmentEntity> departments;
  final String languageCode;
  final CurrentMember? member;
  final ServiceEntity? existing;
  final String? departmentId;
  final CurrencyCode? currency;
  final SaveServicePrice? savePrice;
  final ManageCatalogCubit Function() createCubit;
  final VoidCallback onClose;

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  late final TextEditingController _name;
  late final TextEditingController _other;
  late final TextEditingController _minutes;
  late final TextEditingController _code;
  late List<DepartmentEntity> _departments;
  late String? _departmentId;
  late ServiceType _type;
  late int _length;
  bool _customLength = false;
  bool _more = false;
  Money? _price;
  late ItemCost _cost;

  String get _otherCode => widget.languageCode == 'ar' ? 'en' : 'ar';

  @override
  void initState() {
    super.initState();
    final ServiceEntity? e = widget.existing;
    _departments = widget.departments;
    _name = TextEditingController(text: e?.name ?? '');
    _other = TextEditingController(text: e?.nameI18n[_otherCode] ?? '');
    _length = e?.durationMin ?? 30;
    _customLength = !_lengths.contains(_length);
    _minutes = TextEditingController(text: '$_length');
    _code = TextEditingController(text: e?.code ?? '');
    _departmentId =
        e?.departmentId ??
        widget.departmentId ??
        (_departments.isEmpty ? null : _departments.first.id);
    _type = e?.serviceType ?? ServiceType.consultation;
    _cost = (kind: e?.costKind ?? 'none', value: e?.costValue ?? 0);
    _more =
        (e?.code ?? '').isNotEmpty ||
        (e?.nameI18n[_otherCode] ?? '').isNotEmpty ||
        _cost.kind != 'none';
  }

  DepartmentEntity? _selectedDepartment() {
    for (final DepartmentEntity d in _departments) {
      if (d.id == _departmentId) {
        return d;
      }
    }
    return null;
  }

  @override
  void dispose() {
    _name.dispose();
    _other.dispose();
    _minutes.dispose();
    _code.dispose();
    super.dispose();
  }

  int get _durationMin => _customLength ? (int.tryParse(_minutes.text.trim()) ?? 0) : _length;

  SaveServiceParams _params({bool confirmed = false}) {
    final String name = _name.text.trim();
    final String other = _other.text.trim();
    return SaveServiceParams(
      id: widget.existing?.id,
      departmentId: _departmentId ?? '',
      serviceType: _type,
      name: name,
      nameI18n: <String, String>{
        widget.languageCode: name,
        if (other.isNotEmpty) _otherCode: other,
      },
      durationMin: _durationMin,
      code: _code.text.trim().isEmpty ? null : _code.text.trim(),
      confirmedDuplicate: confirmed,
      member: widget.member,
      costKind: _cost.kind,
      costValue: _cost.value,
    );
  }

  Future<void> _addSpecialty() async {
    final String? id = await showSpecialtyDialog(
      context,
      member: widget.member,
      languageCode: widget.languageCode,
      createCubit: widget.createCubit,
    );
    if (id == null || !mounted) {
      return;
    }
    // The new specialty reaches the list through the live query; show it at once meanwhile.
    final bool known = _departments.any((DepartmentEntity d) => d.id == id);
    setState(() {
      _departmentId = id;
      if (!known) {
        _departments = <DepartmentEntity>[
          ..._departments,
          DepartmentEntity(
            id: id,
            name: CatalogStrings.newSpecialty.tr(),
            nameI18n: const <String, String>{},
            colorIndex: 0,
            isActive: true,
          ),
        ];
      }
    });
  }

  Future<void> _onSaved(String id) async {
    final Money? price = _price;
    if (price != null && widget.savePrice != null) {
      await widget.savePrice!(id, price);
    }
    if (!mounted) {
      return;
    }
    widget.onClose();
    AppToast.show(
      context,
      message: CatalogStrings.serviceSaved.tr(args: <String>[_name.text.trim()]),
      tone: AppTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ManageCatalogCubit, ManageCatalogState>(
      listenWhen: (ManageCatalogState a, ManageCatalogState b) =>
          a.savedId != b.savedId || a.duplicateAsked != b.duplicateAsked,
      listener: (BuildContext context, ManageCatalogState state) async {
        if (state.savedId != null) {
          await _onSaved(state.savedId!);
          return;
        }
        if (state.duplicateAsked) {
          final bool yes = await showAppConfirm(
            context,
            title: CatalogStrings.duplicateTitle.tr(),
            body: CatalogStrings.nameExists.tr(),
            confirmLabel: CatalogStrings.duplicateConfirm.tr(),
            cancelLabel: CommonStrings.back.tr(),
          );
          if (yes && context.mounted) {
            unawaited(context.read<ManageCatalogCubit>().saveService(_params(confirmed: true)));
          }
        }
      },
      builder: (BuildContext context, ManageCatalogState state) {
        final ManageCatalogCubit cubit = context.read<ManageCatalogCubit>();
        return AppSideSheet(
          title: (widget.existing == null ? CatalogStrings.newService : CatalogStrings.saveService)
              .tr(),
          closeTooltip: CommonStrings.back.tr(),
          onCloseRequested: widget.onClose,
          footer: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('service_save'),
              label: CatalogStrings.saveService.tr(),
              isLoading: state.busy,
              onPressed: state.busy || !LicenceWriteScope.canWrite(context)
                  ? null
                  : () => unawaited(cubit.saveService(_params())),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              if (state.failure != null)
                AppStatusChip(label: state.failure!.messageKey.tr(), tone: AppTone.danger),
              AppTextField(
                key: const ValueKey<String>('service_name'),
                controller: _name,
                label: CatalogStrings.fieldName.tr(),
                help: CatalogStrings.infoName.tr(),
                description: CatalogStrings.descName.tr(),
                autofocus: true,
                onSubmitted: (_) => unawaited(cubit.saveService(_params())),
              ),
              AppSelect<DepartmentEntity>(
                key: const ValueKey<String>('service_specialty'),
                label: CatalogStrings.fieldSpecialty.tr(),
                help: CatalogStrings.infoSpecialty.tr(),
                description: CatalogStrings.descSpecialty.tr(),
                items: _departments,
                labelOf: (DepartmentEntity d) => d.displayName(widget.languageCode),
                value: _selectedDepartment(),
                placeholder: CatalogStrings.fieldSpecialty.tr(),
                onChanged: (DepartmentEntity d) => setState(() => _departmentId = d.id),
                addNewLabel: CatalogStrings.addSpecialty.tr(),
                onAddNew: () => unawaited(_addSpecialty()),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s8,
                children: <Widget>[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppInfoLabel(
                      label: CatalogStrings.fieldMinutes.tr(),
                      help: CatalogStrings.infoMinutes.tr(),
                      description: CatalogStrings.descMinutes.tr(),
                    ),
                  ),
                  Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
                      for (final int m in _lengths)
                        AppChip(
                          key: ValueKey<String>('service_length_$m'),
                          label: CatalogStrings.minutes.tr(args: <String>['$m']),
                          selected: !_customLength && _length == m,
                          onPressed: () => setState(() {
                            _customLength = false;
                            _length = m;
                          }),
                        ),
                      AppChip(
                        key: const ValueKey<String>('service_length_other'),
                        label: CatalogStrings.lengthOther.tr(),
                        selected: _customLength,
                        onPressed: () => setState(() => _customLength = true),
                      ),
                    ],
                  ),
                  if (_customLength)
                    AppTextField(
                      key: const ValueKey<String>('service_minutes'),
                      controller: _minutes,
                      label: CatalogStrings.fieldMinutes.tr(),
                      kind: AppTextFieldKind.number,
                      ltr: true,
                    ),
                ],
              ),
              if (widget.existing == null && widget.currency != null && widget.savePrice != null)
                AppMoneyField(
                  key: const ValueKey<String>('service_price'),
                  currency: widget.currency!,
                  label: CatalogStrings.priceOptional.tr(),
                  help: CatalogStrings.infoPrice.tr(),
                  description: CatalogStrings.descPrice.tr(),
                  onChanged: (Money? m) => _price = m,
                ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton(
                  key: const ValueKey<String>('service_more'),
                  label: (_more ? CatalogStrings.lessDetails : CatalogStrings.moreDetails).tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => setState(() => _more = !_more),
                ),
              ),
              if (_more) ...<Widget>[
                AppTextField(
                  key: const ValueKey<String>('service_other_name'),
                  controller: _other,
                  label: CatalogStrings.otherLanguageName.tr(
                    args: <String>[_otherCode.toUpperCase()],
                  ),
                  help: CatalogStrings.infoOtherName.tr(),
                  description: CatalogStrings.descOtherName.tr(),
                  ltr: _otherCode == 'en',
                ),
                Column(
                  key: const ValueKey<String>('service_type'),
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    AppInfoLabel(
                      label: CatalogStrings.fieldType.tr(),
                      help: CatalogStrings.infoType.tr(),
                      description: CatalogStrings.descType.tr(),
                      style: context.type.label,
                    ),
                    Wrap(
                      spacing: AppSizes.s8,
                      runSpacing: AppSizes.s8,
                      children: <Widget>[
                        for (final (ServiceType t, String label) in <(ServiceType, String)>[
                          (ServiceType.consultation, CatalogStrings.typeConsultation),
                          (ServiceType.followUp, CatalogStrings.typeFollowUp),
                          (ServiceType.procedure, CatalogStrings.typeProcedure),
                          (ServiceType.session, CatalogStrings.typeSession),
                          (ServiceType.other, CatalogStrings.typeOther),
                        ])
                          AppChip(
                            key: ValueKey<String>('service_type_${t.name}'),
                            label: label.tr(),
                            selected: _type == t,
                            onPressed: () => setState(() => _type = t),
                          ),
                      ],
                    ),
                  ],
                ),
                AppTextField(
                  key: const ValueKey<String>('service_code'),
                  controller: _code,
                  label: CatalogStrings.fieldCode.tr(),
                  help: CatalogStrings.infoCode.tr(),
                  description: CatalogStrings.descCode.tr(),
                  ltr: true,
                ),
                if (widget.currency != null)
                  ItemCostField(
                    initial: _cost,
                    currency: widget.currency!,
                    onChanged: (ItemCost c) => _cost = c,
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SpecialtyForm extends StatefulWidget {
  const _SpecialtyForm({required this.languageCode, required this.member, this.existing});

  final String languageCode;
  final CurrentMember? member;
  final DepartmentEntity? existing;

  @override
  State<_SpecialtyForm> createState() => _SpecialtyFormState();
}

class _SpecialtyFormState extends State<_SpecialtyForm> {
  late final TextEditingController _name = TextEditingController(
    text: widget.existing?.displayName(widget.languageCode) ?? '',
  );
  late final TextEditingController _other = TextEditingController(
    text: widget.existing?.nameI18n[_otherCode] ?? '',
  );
  late int _color = widget.existing?.colorIndex ?? 0;

  String get _otherCode => widget.languageCode == 'ar' ? 'en' : 'ar';

  @override
  void dispose() {
    _name.dispose();
    _other.dispose();
    super.dispose();
  }

  void _save(ManageCatalogCubit cubit) {
    final String name = _name.text.trim();
    final String other = _other.text.trim();
    unawaited(
      cubit.saveDepartment(
        SaveDepartmentParams(
          id: widget.existing?.id,
          name: name,
          nameI18n: <String, String>{
            ...?widget.existing?.nameI18n,
            widget.languageCode: name,
            if (other.isNotEmpty) _otherCode: other,
          },
          colorIndex: _color,
          member: widget.member,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ManageCatalogCubit, ManageCatalogState>(
      listenWhen: (ManageCatalogState a, ManageCatalogState b) => a.savedId != b.savedId,
      listener: (BuildContext context, ManageCatalogState state) {
        if (state.savedId != null) {
          Navigator.of(context).pop(state.savedId);
        }
      },
      builder: (BuildContext context, ManageCatalogState state) {
        final ManageCatalogCubit cubit = context.read<ManageCatalogCubit>();
        return AppDialog(
          title:
              (widget.existing == null
                      ? CatalogStrings.newSpecialty
                      : CatalogStrings.editSpecialtyTitle)
                  .tr(),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              if (state.failure != null)
                AppStatusChip(label: state.failure!.messageKey.tr(), tone: AppTone.danger),
              AppTextField(
                key: const ValueKey<String>('specialty_name'),
                controller: _name,
                label: CatalogStrings.fieldName.tr(),
                help: CatalogStrings.infoSpecialtyName.tr(),
                description: CatalogStrings.descSpecialtyName.tr(),
                autofocus: true,
                onSubmitted: (_) => _save(cubit),
              ),
              AppTextField(
                key: const ValueKey<String>('specialty_other_name'),
                controller: _other,
                label: CatalogStrings.otherLanguageName.tr(
                  args: <String>[_otherCode.toUpperCase()],
                ),
                help: CatalogStrings.infoOtherName.tr(),
                description: CatalogStrings.descOtherName.tr(),
                ltr: _otherCode == 'en',
              ),
              _ColorPicker(
                key: const ValueKey<String>('specialty_color'),
                value: _color,
                onChanged: (int c) => setState(() => _color = c),
              ),
            ],
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.back.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(),
            ),
            AppButton(
              key: const ValueKey<String>('specialty_save'),
              label: CatalogStrings.saveSpecialty.tr(),
              isLoading: state.busy,
              onPressed: state.busy ? null : () => _save(cubit),
            ),
          ],
        );
      },
    );
  }
}

/// The specialty colours as round swatches; the chosen one has a ring and a check.
class _ColorPicker extends StatelessWidget {
  const _ColorPicker({required this.value, required this.onChanged, super.key});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppInfoLabel(
          label: CatalogStrings.specialtyColor.tr(),
          help: CatalogStrings.infoColor.tr(),
          description: CatalogStrings.descColor.tr(),
          style: context.type.label,
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (int i = 0; i < AppColors.departmentHues.length; i++)
              AppPressable(
                key: ValueKey<String>('specialty_color_$i'),
                semanticLabel: '${CatalogStrings.specialtyColor.tr()} ${i + 1}',
                radius: AppSizes.s16,
                onPressed: () => onChanged(i),
                builder: (BuildContext _, PressState _) => Container(
                  width: AppSizes.s32,
                  height: AppSizes.s32,
                  decoration: BoxDecoration(
                    color: AppColors.departmentHues[i],
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: i == value ? c.textPrimary : c.surface,
                      width: i == value ? 3 : 1,
                    ),
                  ),
                  child: i == value ? Icon(AppIcons.check, size: 16, color: c.surface) : null,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
