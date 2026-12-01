import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/tts/data/name_gender_guess.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/presentation/service_sheet.dart' show mergeDepartments;
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

/// New or edit doctor (specs/003 T092), in a side sheet like the patient form. Returns the
/// doctor's id when saved, null when closed. A clinic with no specialty yet adds one in place.
Future<String?> showDoctorSheet(
  BuildContext context, {
  required List<DepartmentEntity> departments,
  required DoctorActions actions,
  DoctorEntity? doctor,
  Stream<List<DepartmentEntity>>? departmentsLive,
}) {
  return showAppSideSheet<String>(
    context,
    builder: (BuildContext _) => _DoctorForm(
      departments: departments,
      departmentsLive: departmentsLive,
      actions: actions,
      doctor: doctor,
    ),
  );
}

class _DoctorForm extends StatefulWidget {
  const _DoctorForm({
    required this.departments,
    required this.actions,
    this.doctor,
    this.departmentsLive,
  });

  final List<DepartmentEntity> departments;

  /// The specialties as they change: the picker follows them (review B item 2).
  final Stream<List<DepartmentEntity>>? departmentsLive;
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
  late final TextEditingController _spoken = TextEditingController(
    text: widget.doctor?.spokenName ?? '',
  );

  /// «دكتور / دكتورة» (review A item 12): the form's choice, else a guess from the name for a new doctor.
  late PatientGender? _gender = widget.doctor?.gender;
  bool _genderPicked = false;

  Future<void> _guessGender() async {
    if (_genderPicked || widget.doctor?.gender != null) {
      return;
    }
    final PatientGender? g = await NameGenderGuess.of(_name.text);
    if (mounted && !_genderPicked) {
      setState(() => _gender = g);
    }
  }

  late String? _departmentId =
      widget.doctor?.departmentId ??
      (_activeOf(widget.departments).length == 1 ? _activeOf(widget.departments).first.id : null);
  late List<DepartmentEntity> _departments = widget.departments;

  static List<DepartmentEntity> _activeOf(List<DepartmentEntity> l) =>
      l.where((DepartmentEntity d) => d.isActive).toList();

  StreamSubscription<List<DepartmentEntity>>? _live;

  /// Specialties added from this form that the live list has not shown yet.
  final List<DepartmentEntity> _pending = <DepartmentEntity>[];

  @override
  void initState() {
    super.initState();
    _live = widget.departmentsLive?.listen((List<DepartmentEntity> l) {
      if (mounted) {
        setState(() => _departments = mergeDepartments(l, _pending));
      }
    });
  }

  Future<void> _addSpecialty() async {
    final Future<DepartmentEntity?> Function(BuildContext context)? add =
        widget.actions.addSpecialty;
    if (add == null) {
      return;
    }
    final DepartmentEntity? added = await add(context);
    if (added == null || !mounted) {
      return;
    }
    // Shown at once with the name just typed (never a placeholder); the live list follows.
    setState(() {
      _departmentId = added.id;
      _pending.add(added);
      _departments = mergeDepartments(_departments, _pending);
    });
  }

  late bool _offersAll = widget.doctor?.offersAllOfSpecialty ?? true;
  late bool _shownOnline = widget.doctor?.shownOnline ?? true;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    unawaited(_live?.cancel());
    _name.dispose();
    _title.dispose();
    _phone.dispose();
    _notes.dispose();
    _spoken.dispose();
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
        gender: _gender,
        spokenName: _spoken.text,
        shownOnline: _shownOnline,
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
        _error = failure.messageKey.trMessage();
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
    final List<DepartmentEntity> active = _activeOf(_departments);
    DepartmentEntity? selected;
    for (final DepartmentEntity d in active) {
      if (d.id == _departmentId) {
        selected = d;
      }
    }
    return AppSideSheet(
      title: (widget.doctor == null ? DoctorsStrings.sheetNewTitle : DoctorsStrings.sheetEditTitle)
          .tr(),
      closeTooltip: CommonStrings.cancel.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
          ),
          AppButton(
            key: const ValueKey<String>('doctor_save'),
            label: DoctorsStrings.save.tr(),
            isLoading: _saving,
            onPressed: _saving ? null : () => _save(),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          if (_error != null) AppStatusChip(label: _error!, tone: AppTone.danger),
          AppTextField(
            key: const ValueKey<String>('doctor_name'),
            controller: _name,
            label: DoctorsStrings.fieldName.tr(),
            help: DoctorsStrings.infoName.tr(),
            description: DoctorsStrings.descName.tr(),
            autofocus: true,
            onChanged: (_) => unawaited(_guessGender()),
          ),
          AppSegmented<PatientGender?>(
            key: const ValueKey<String>('doctor_gender'),
            label: DoctorsStrings.genderLabel.tr(),
            description: DoctorsStrings.genderHelp.tr(),
            value: _gender,
            onChanged: (PatientGender? g) => setState(() {
              _gender = g;
              _genderPicked = true;
            }),
            segments: <AppSegment<PatientGender?>>[
              AppSegment<PatientGender?>(
                value: PatientGender.male,
                label: DoctorsStrings.genderMale.tr(),
              ),
              AppSegment<PatientGender?>(
                value: PatientGender.female,
                label: DoctorsStrings.genderFemale.tr(),
              ),
            ],
          ),
          AppTextField(
            key: const ValueKey<String>('doctor_title'),
            controller: _title,
            label: DoctorsStrings.fieldTitle.tr(),
            help: DoctorsStrings.infoTitle.tr(),
            hint: DoctorsStrings.fieldTitleHint.tr(),
          ),
          AppSelect<DepartmentEntity>(
            key: const ValueKey<String>('doctor_specialty'),
            items: active,
            labelOf: (DepartmentEntity d) => d.displayName(context.locale.languageCode),
            value: selected,
            placeholder: DoctorsStrings.fieldSpecialtyPlaceholder.tr(),
            label: DoctorsStrings.fieldSpecialty.tr(),
            help: DoctorsStrings.infoSpecialty.tr(),
            description: DoctorsStrings.descSpecialty.tr(),
            onChanged: (DepartmentEntity d) => setState(() => _departmentId = d.id),
            addNewLabel: widget.actions.addSpecialty == null
                ? null
                : CatalogStrings.addSpecialty.tr(),
            onAddNew: widget.actions.addSpecialty == null ? null : () => _addSpecialty(),
          ),
          AppTextField(
            key: const ValueKey<String>('doctor_phone'),
            controller: _phone,
            label: DoctorsStrings.fieldPhone.tr(),
            help: DoctorsStrings.infoPhone.tr(),
            description: DoctorsStrings.descPhone.tr(),
            kind: AppTextFieldKind.phone,
          ),
          AppTextField(
            key: const ValueKey<String>('doctor_notes'),
            controller: _notes,
            label: DoctorsStrings.fieldNotes.tr(),
            help: DoctorsStrings.infoNotes.tr(),
            description: DoctorsStrings.descNotes.tr(),
            kind: AppTextFieldKind.multiline,
          ),
          // Only when editing, empty by default (review A item 10).
          if (widget.doctor != null)
            AppTextField(
              key: const ValueKey<String>('doctor_spoken_name'),
              controller: _spoken,
              label: PatientsStrings.spokenNameLabel.tr(),
              description: PatientsStrings.spokenNameHint.tr(),
              maxLength: 120,
            ),
          AppCheckbox(
            value: _offersAll,
            label: DoctorsStrings.fieldOffersAll.tr(),
            help: DoctorsStrings.infoOffersAll.tr(),
            description: DoctorsStrings.descOffersAll.tr(),
            onChanged: (bool v) => setState(() => _offersAll = v),
          ),
          AppCheckbox(
            key: const ValueKey<String>('doctor_shown_online'),
            value: _shownOnline,
            label: DoctorsStrings.shownOnline.tr(),
            help: DoctorsStrings.infoShownOnline.tr(),
            description: DoctorsStrings.descShownOnline.tr(),
            onChanged: (bool v) => setState(() => _shownOnline = v),
          ),
        ],
      ),
    );
  }
}
