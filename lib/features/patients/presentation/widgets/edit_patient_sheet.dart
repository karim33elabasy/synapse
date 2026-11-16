import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/draft_scope.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/phone_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_fields.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_form.dart';
import 'package:synapse/features/patients/presentation/widgets/phone_matches_panel.dart';

/// How the edit sheet ended.
class EditSheetResult {
  const EditSheetResult.saved(PatientEntity this.patient) : existingPatientId = null;
  const EditSheetResult.openExisting(String this.existingPatientId) : patient = null;

  final PatientEntity? patient;

  /// The new phone belongs to this patient and "same person" was chosen.
  final String? existingPatientId;
}

Future<EditSheetResult?> showEditPatientSheet(
  BuildContext context, {
  required PatientsFactory factory,
  required ClockService clock,
  required PatientEntity patient,
}) {
  return showAppSideSheet<EditSheetResult>(
    context,
    width: AppSizes.sheetWide,
    builder: (_) => MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<PatientCubit>(create: (_) => factory.createPatientCubit()),
        BlocProvider<PhoneMatchesCubit>(
          create: (_) => factory.createPhoneMatchesCubit(exceptPatientId: patient.id),
        ),
      ],
      child: EditPatientSheet(patient: patient, clock: clock),
    ),
  );
}

/// Edit a patient's basic details. Same rules and guidance as registration.
class EditPatientSheet extends StatefulWidget {
  const EditPatientSheet({required this.patient, required this.clock, super.key});

  final PatientEntity patient;
  final ClockService clock;

  @override
  State<EditPatientSheet> createState() => _EditPatientSheetState();
}

class _EditPatientSheetState extends State<EditPatientSheet> {
  late final EditPatientForm _form = EditPatientForm(widget.patient, widget.clock.now());
  final Map<String, String> _errors = <String, String>{};

  late final DraftHandle _draft = DraftHandle(
    hasContent: () => _form.isDirty,
    discard: () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    },
  );
  DraftRegistry? _drafts;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drafts ??= DraftScope.maybeOf(context)?..add(_draft);
  }

  @override
  void dispose() {
    _drafts?.remove(_draft);
    _form.dispose();
    super.dispose();
  }

  void _showError(ValidationFailure f) {
    setState(() => _errors[f.field] = f.messageKey.tr());
    _form.focus[f.field]?.requestFocus();
  }

  Future<void> _save({String? familyOfPatientId}) async {
    setState(_errors.clear);
    final UpdatePatientParams? params = _form.toParams(familyOfPatientId: familyOfPatientId).fold((
      ValidationFailure f,
    ) {
      _showError(f);
      return null;
    }, (UpdatePatientParams p) => p);
    if (params == null) {
      return;
    }
    // A changed phone that belongs to someone else needs the "same person?" answer first.
    if (familyOfPatientId == null &&
        _form.phoneChanged &&
        PhoneUtil.parse(_form.phone.text) != null) {
      final List<PatientSummaryEntity> matches = await context.read<PhoneMatchesCubit>().lookUp(
        _form.phone.text,
      );
      if (!mounted || matches.isNotEmpty) {
        return;
      }
    }
    await context.read<PatientCubit>().update(params);
  }

  Future<void> _close() async {
    if (_form.isDirty) {
      final bool discard = await showAppConfirm(
        context,
        title: PatientsStrings.discardTitle.tr(),
        body: PatientsStrings.discardBody.tr(),
        confirmLabel: PatientsStrings.discardConfirm.tr(),
        cancelLabel: PatientsStrings.discardKeep.tr(),
        danger: true,
      );
      if (!discard || !mounted) {
        return;
      }
    }
    Navigator.of(context).pop();
  }

  void _onState(BuildContext context, PatientState state) {
    if (state is SuccessUpdatePatientState) {
      Navigator.of(context).pop(EditSheetResult.saved(state.patient));
    } else if (state is FailurePatientState) {
      final Failure f = state.failure;
      if (f is ValidationFailure) {
        _showError(f);
      } else {
        AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PatientCubit, PatientState>(
      listener: _onState,
      builder: (BuildContext context, PatientState state) {
        final bool saving = state is LoadingPatientState;
        final List<PatientSummaryEntity> matches = _form.phoneChanged
            ? context.watch<PhoneMatchesCubit>().state
            : const <PatientSummaryEntity>[];
        final bool mustChoose = matches.isNotEmpty;
        return AppSideSheet(
          title: PatientsStrings.editTitle.tr(),
          closeTooltip: PatientsStrings.close.tr(),
          onCloseRequested: _close,
          footer: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              AppButton(
                label: PatientsStrings.cancel.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: _close,
              ),
              if (!mustChoose) ...<Widget>[
                const SizedBox(width: AppSizes.s8),
                AppButton(
                  key: const ValueKey<String>('edit_save'),
                  label: PatientsStrings.editSave.tr(),
                  shortcutHint: 'Ctrl S',
                  isLoading: saving,
                  onPressed: LicenceWriteScope.canWrite(context) ? _save : null,
                ),
              ],
            ],
          ),
          child: CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.keyS, control: true): () {
                if (!mustChoose) {
                  _save();
                }
              },
            },
            child: EditPatientFields(
              form: _form,
              errors: _errors,
              onChanged: (String field) => setState(() => _errors.remove(field)),
              onPhoneChanged: context.read<PhoneMatchesCubit>().phoneChanged,
              phoneMatches: mustChoose
                  ? PhoneMatchesPanel(
                      matches: matches,
                      isSaving: saving,
                      onSamePerson: (PatientSummaryEntity p) {
                        Navigator.of(context).pop(EditSheetResult.openExisting(p.id));
                      },
                      onFamilyMember: () => _save(familyOfPatientId: matches.first.id),
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }
}
