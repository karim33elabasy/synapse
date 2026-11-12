import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';

/// New or edit doctor (specs/003 T092). Returns the doctor's id when saved, null when closed.
Future<String?> showDoctorSheet(
  BuildContext context, {
  required List<DepartmentEntity> departments,
  required DoctorActions actions,
  DoctorEntity? doctor,
}) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext _) =>
        _DoctorForm(departments: departments, actions: actions, doctor: doctor),
  );
}

class _DoctorForm extends StatefulWidget {
  const _DoctorForm({required this.departments, required this.actions, this.doctor});

  final List<DepartmentEntity> departments;
  final DoctorActions actions;
  final DoctorEntity? doctor;

  @override
  State<_DoctorForm> createState() => _DoctorFormState();
}

class _DoctorFormState extends State<_DoctorForm> {
  late final TextEditingController _name = TextEditingController(text: widget.doctor?.name ?? '');
  late final TextEditingController _title = TextEditingController(text: widget.doctor?.title ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.doctor?.phone ?? '');
  late final TextEditingController _notes = TextEditingController(text: widget.doctor?.notes ?? '');
  late String? _departmentId = widget.doctor?.departmentId;
  late bool _offersAll = widget.doctor?.offersAllOfSpecialty ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _title.dispose();
    _phone.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save({bool confirmed = false}) async {
    final String? departmentId = _departmentId;
    if (departmentId == null) {
      setState(() => _error = DoctorsStrings.fieldSpecialtyPlaceholder.tr());
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final Either<Failure, String> result = await widget.actions.saveUsecase(
      params: SaveDoctorParams(
        id: widget.doctor?.id,
        name: _name.text,
        title: _title.text,
        departmentId: departmentId,
        phoneInput: _phone.text,
        notes: _notes.text,
        branchIds: widget.doctor?.branchIds,
        offersAllOfSpecialty: _offersAll,
        confirmedDuplicate: confirmed,
        member: widget.actions.member,
      ),
    );
    if (!mounted) {
      return;
    }
    final Failure? failure = result.fold((Failure f) => f, (_) => null);
    if (failure is NameExistsWarning) {
      setState(() => _saving = false);
      final bool sureSave = await _confirmDuplicate();
      if (sureSave && mounted) {
        await _save(confirmed: true);
      }
      return;
    }
    if (failure != null) {
      setState(() {
        _saving = false;
        _error = failure.messageKey.tr();
      });
      return;
    }
    Navigator.of(context).pop(result.getOrElse(() => ''));
  }

  Future<bool> _confirmDuplicate() async {
    final bool? sure = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AppDialog(
        title: DoctorsStrings.duplicateTitle.tr(),
        body: Text(DoctorsStrings.duplicateBody.tr()),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(false),
          ),
          AppButton(
            label: DoctorsStrings.duplicateSave.tr(),
            onPressed: () => Navigator.of(dialogContext).pop(true),
          ),
        ],
      ),
    );
    return sure ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final List<DepartmentEntity> active = widget.departments
        .where((DepartmentEntity d) => d.isActive)
        .toList();
    DepartmentEntity? selected;
    for (final DepartmentEntity d in active) {
      if (d.id == _departmentId) {
        selected = d;
      }
    }
    return AppDialog(
      title: (widget.doctor == null ? DoctorsStrings.sheetNewTitle : DoctorsStrings.sheetEditTitle)
          .tr(),
      body: SizedBox(
        width: AppSizes.s16 * 40,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            AppTextField(controller: _name, label: DoctorsStrings.fieldName.tr(), autofocus: true),
            const SizedBox(height: AppSizes.s12),
            AppTextField(
              controller: _title,
              label: DoctorsStrings.fieldTitle.tr(),
              hint: DoctorsStrings.fieldTitleHint.tr(),
            ),
            const SizedBox(height: AppSizes.s12),
            AppSelect<DepartmentEntity>(
              items: active,
              labelOf: (DepartmentEntity d) => d.displayName(context.locale.languageCode),
              value: selected,
              placeholder: DoctorsStrings.fieldSpecialtyPlaceholder.tr(),
              label: DoctorsStrings.fieldSpecialty.tr(),
              onChanged: (DepartmentEntity d) => setState(() => _departmentId = d.id),
            ),
            const SizedBox(height: AppSizes.s12),
            AppTextField(
              controller: _phone,
              label: DoctorsStrings.fieldPhone.tr(),
              kind: AppTextFieldKind.phone,
            ),
            const SizedBox(height: AppSizes.s12),
            AppTextField(
              controller: _notes,
              label: DoctorsStrings.fieldNotes.tr(),
              kind: AppTextFieldKind.multiline,
            ),
            const SizedBox(height: AppSizes.s12),
            AppCheckbox(
              value: _offersAll,
              label: DoctorsStrings.fieldOffersAll.tr(),
              onChanged: (bool v) => setState(() => _offersAll = v),
            ),
            if (_error != null) ...<Widget>[const SizedBox(height: AppSizes.s12), Text(_error!)],
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          label: DoctorsStrings.save.tr(),
          isLoading: _saving,
          onPressed: _saving ? null : () => _save(),
        ),
      ],
    );
  }
}
