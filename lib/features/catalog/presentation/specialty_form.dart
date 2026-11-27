import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';

/// Saves a specialty; the id on success.
typedef SaveSpecialty = Future<Either<Failure, String>> Function(SaveDepartmentParams params);

/// The ONE specialty form (review B item 2): the doctor form, the service form, the catalog and
/// Settings / setup "Other" all use it. The Arabic name is required, the English one optional, and
/// the colour is the swatch row (pre-chosen). Returns the saved specialty with the names typed, so
/// the picker that opened it shows the real name at once (the live list follows).
Future<DepartmentEntity?> showSpecialtyForm(
  BuildContext context, {
  required SaveSpecialty save,
  required CurrentMember? member,
  DepartmentEntity? existing,
  int colorIndex = 0,
}) {
  return showAppDialog<DepartmentEntity>(
    context,
    builder: (BuildContext _) => _SpecialtyForm(
      save: save,
      member: member,
      existing: existing,
      colorIndex: existing?.colorIndex ?? colorIndex,
    ),
  );
}

class _SpecialtyForm extends StatefulWidget {
  const _SpecialtyForm({
    required this.save,
    required this.member,
    required this.colorIndex,
    this.existing,
  });

  final SaveSpecialty save;
  final CurrentMember? member;
  final DepartmentEntity? existing;
  final int colorIndex;

  @override
  State<_SpecialtyForm> createState() => _SpecialtyFormState();
}

class _SpecialtyFormState extends State<_SpecialtyForm> {
  late final TextEditingController _ar = TextEditingController(
    text: widget.existing?.nameI18n['ar'] ?? widget.existing?.name ?? '',
  );
  late final TextEditingController _en = TextEditingController(
    text: widget.existing?.nameI18n['en'] ?? '',
  );
  late int _color = widget.colorIndex;
  bool _busy = false;
  bool _arMissing = false;
  Failure? _failure;

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final String ar = _ar.text.trim();
    final String en = _en.text.trim();
    if (ar.isEmpty) {
      setState(() => _arMissing = true);
      return;
    }
    final Map<String, String> names = <String, String>{
      ...?widget.existing?.nameI18n,
      'ar': ar,
      if (en.isNotEmpty) 'en': en,
    };
    if (en.isEmpty) {
      names.remove('en');
    }
    setState(() {
      _busy = true;
      _failure = null;
      _arMissing = false;
    });
    final Either<Failure, String> r = await widget.save(
      SaveDepartmentParams(
        id: widget.existing?.id,
        name: ar,
        nameI18n: names,
        colorIndex: _color,
        member: widget.member,
      ),
    );
    if (!mounted) {
      return;
    }
    r.fold(
      (Failure f) => setState(() {
        _busy = false;
        _failure = f;
      }),
      (String id) => Navigator.of(context).pop(
        DepartmentEntity(
          id: id,
          name: ar,
          nameI18n: names,
          colorIndex: _color,
          isActive: widget.existing?.isActive ?? true,
          presetKey: widget.existing?.presetKey,
          followUp: widget.existing?.followUp,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
          if (_failure != null)
            AppStatusChip(label: _failure!.messageKey.tr(), tone: AppTone.danger),
          AppTextField(
            key: const ValueKey<String>('specialty_name'),
            controller: _ar,
            label: CatalogStrings.specialtyNameAr.tr(),
            help: CatalogStrings.infoSpecialtyName.tr(),
            description: CatalogStrings.descSpecialtyName.tr(),
            errorText: _arMissing ? CatalogStrings.specialtyNameArNeeded.tr() : null,
            autofocus: true,
            onSubmitted: (_) => unawaited(_save()),
          ),
          AppTextField(
            key: const ValueKey<String>('specialty_other_name'),
            controller: _en,
            label: CatalogStrings.specialtyNameEn.tr(),
            help: CatalogStrings.infoOtherName.tr(),
            ltr: true,
            onSubmitted: (_) => unawaited(_save()),
          ),
          SpecialtyColorPicker(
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
          isLoading: _busy,
          onPressed: _busy ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

/// The specialty colours as round swatches; the chosen one has a ring and a check.
class SpecialtyColorPicker extends StatelessWidget {
  const SpecialtyColorPicker({required this.value, required this.onChanged, super.key});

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
