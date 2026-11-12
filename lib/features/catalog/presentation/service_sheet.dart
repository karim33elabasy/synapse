import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/params/manage_params.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';

/// New service or change of one (specs/003 T080). A name already used in the specialty asks first.
Future<void> showServiceSheet(
  BuildContext context, {
  required List<DepartmentEntity> departments,
  required String languageCode,
  required CurrentMember? member,
  required ManageCatalogCubit Function() createCubit,
  ServiceEntity? existing,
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
          onClose: () => Navigator.of(sheet).pop(),
        ),
      );
    },
  );
}

/// Opens a small dialog for a new specialty: its name. Returns the new specialty's id when saved.
Future<String?> showSpecialtyDialog(
  BuildContext context, {
  required CurrentMember? member,
  required ManageCatalogCubit Function() createCubit,
  required String languageCode,
}) {
  return showDialog<String>(
    context: context,
    builder: (BuildContext dialogContext) => BlocProvider<ManageCatalogCubit>(
      create: (_) => createCubit(),
      child: _SpecialtyForm(languageCode: languageCode, member: member),
    ),
  );
}

class _ServiceForm extends StatefulWidget {
  const _ServiceForm({
    required this.departments,
    required this.languageCode,
    required this.member,
    required this.onClose,
    this.existing,
  });

  final List<DepartmentEntity> departments;
  final String languageCode;
  final CurrentMember? member;
  final ServiceEntity? existing;
  final VoidCallback onClose;

  @override
  State<_ServiceForm> createState() => _ServiceFormState();
}

class _ServiceFormState extends State<_ServiceForm> {
  late final TextEditingController _name;
  late final TextEditingController _other;
  late final TextEditingController _minutes;
  late final TextEditingController _code;
  late String? _departmentId;
  late ServiceType _type;

  String get _otherCode => widget.languageCode == 'ar' ? 'en' : 'ar';

  @override
  void initState() {
    super.initState();
    final ServiceEntity? e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _other = TextEditingController(text: e?.nameI18n[_otherCode] ?? '');
    _minutes = TextEditingController(text: '${e?.durationMin ?? 30}');
    _code = TextEditingController(text: e?.code ?? '');
    _departmentId =
        e?.departmentId ?? (widget.departments.isEmpty ? null : widget.departments.first.id);
    _type = e?.serviceType ?? ServiceType.procedure;
  }

  DepartmentEntity? _selectedDepartment() {
    for (final DepartmentEntity d in widget.departments) {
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
      durationMin: int.tryParse(_minutes.text.trim()) ?? 0,
      code: _code.text.trim().isEmpty ? null : _code.text.trim(),
      confirmedDuplicate: confirmed,
      member: widget.member,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ManageCatalogCubit, ManageCatalogState>(
      listener: (BuildContext context, ManageCatalogState state) async {
        if (state.savedId != null) {
          widget.onClose();
          AppToast.show(context, message: CatalogStrings.saveService.tr(), tone: AppTone.success);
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
              onPressed: state.busy
                  ? null
                  : () => unawaited(context.read<ManageCatalogCubit>().saveService(_params())),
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
                autofocus: true,
              ),
              AppTextField(
                key: const ValueKey<String>('service_other_name'),
                controller: _other,
                label: CatalogStrings.fieldOtherName.tr(args: <String>[_otherCode.toUpperCase()]),
                ltr: _otherCode == 'en',
              ),
              AppSelect<DepartmentEntity>(
                key: const ValueKey<String>('service_specialty'),
                label: CatalogStrings.fieldSpecialty.tr(),
                items: widget.departments,
                labelOf: (DepartmentEntity d) => d.displayName(widget.languageCode),
                value: _selectedDepartment(),
                placeholder: CatalogStrings.fieldSpecialty.tr(),
                onChanged: (DepartmentEntity d) => setState(() => _departmentId = d.id),
                addNewLabel: CatalogStrings.addSpecialty.tr(),
                onAddNew: () async {
                  final String? id = await showSpecialtyDialog(
                    context,
                    member: widget.member,
                    languageCode: widget.languageCode,
                    createCubit: () => context.read<ManageCatalogCubit>(),
                  );
                  if (id != null && mounted) {
                    setState(() => _departmentId = id);
                  }
                },
              ),
              AppSegmented<ServiceType>(
                key: const ValueKey<String>('service_type'),
                label: CatalogStrings.fieldType.tr(),
                value: _type,
                onChanged: (ServiceType t) => setState(() => _type = t),
                segments: <AppSegment<ServiceType>>[
                  AppSegment<ServiceType>(
                    value: ServiceType.consultation,
                    label: CatalogStrings.typeConsultation.tr(),
                  ),
                  AppSegment<ServiceType>(
                    value: ServiceType.followUp,
                    label: CatalogStrings.typeFollowUp.tr(),
                  ),
                  AppSegment<ServiceType>(
                    value: ServiceType.procedure,
                    label: CatalogStrings.typeProcedure.tr(),
                  ),
                  AppSegment<ServiceType>(
                    value: ServiceType.session,
                    label: CatalogStrings.typeSession.tr(),
                  ),
                  AppSegment<ServiceType>(
                    value: ServiceType.other,
                    label: CatalogStrings.typeOther.tr(),
                  ),
                ],
              ),
              AppTextField(
                key: const ValueKey<String>('service_minutes'),
                controller: _minutes,
                label: CatalogStrings.fieldMinutes.tr(),
                kind: AppTextFieldKind.number,
                ltr: true,
              ),
              AppTextField(
                key: const ValueKey<String>('service_code'),
                controller: _code,
                label: CatalogStrings.fieldCode.tr(),
                ltr: true,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SpecialtyForm extends StatefulWidget {
  const _SpecialtyForm({required this.languageCode, required this.member});

  final String languageCode;
  final CurrentMember? member;

  @override
  State<_SpecialtyForm> createState() => _SpecialtyFormState();
}

class _SpecialtyFormState extends State<_SpecialtyForm> {
  final TextEditingController _name = TextEditingController();
  int _color = 0;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ManageCatalogCubit, ManageCatalogState>(
      listener: (BuildContext context, ManageCatalogState state) {
        if (state.savedId != null) {
          Navigator.of(context).pop(state.savedId);
        }
      },
      builder: (BuildContext context, ManageCatalogState state) {
        return AppDialog(
          title: CatalogStrings.newSpecialty.tr(),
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
                autofocus: true,
              ),
              AppSegmented<int>(
                key: const ValueKey<String>('specialty_color'),
                label: CatalogStrings.specialtyColor.tr(),
                value: _color,
                onChanged: (int c) => setState(() => _color = c),
                segments: <AppSegment<int>>[
                  for (int i = 0; i < 8; i++) AppSegment<int>(value: i, label: '${i + 1}'),
                ],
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
              onPressed: state.busy
                  ? null
                  : () => context.read<ManageCatalogCubit>().saveDepartment(
                      SaveDepartmentParams(
                        name: _name.text.trim(),
                        nameI18n: <String, String>{widget.languageCode: _name.text.trim()},
                        colorIndex: _color,
                        member: widget.member,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}
