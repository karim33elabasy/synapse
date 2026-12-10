import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/draft_scope.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/params/update_patient_params.dart';
import 'package:synapse/features/patients/presentation/manager/national_id_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/phone_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/set_guardian_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_fields.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_form.dart';
import 'package:synapse/features/patients/presentation/widgets/national_id_matches_panel.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_filter_labels.dart'
    show heardFromLabel;
import 'package:synapse/features/patients/presentation/widgets/phone_matches_panel.dart';

/// How the edit sheet ended.
class EditSheetResult {
  const EditSheetResult.saved(PatientEntity this.patient) : existingPatientId = null;
  const EditSheetResult.openExisting(String this.existingPatientId) : patient = null;

  final PatientEntity? patient;

  /// The new phone belongs to this patient and "same person" was chosen.
  final String? existingPatientId;
}

/// The clinic's national-ID rules as the edit sheet needs them.
class NationalIdPolicy {
  const NationalIdPolicy({
    required this.rule,
    required this.mode,
    required this.label,
    this.isEgypt = false,
  });

  final NationalIdRule rule;
  final NationalIdMode mode;

  /// Field label in the clinic's language (clinic override or the country default).
  final String label;

  /// Egypt's ID carries birth date and gender, so they can be filled from it.
  final bool isEgypt;
}

Future<EditSheetResult?> showEditPatientSheet(
  BuildContext context, {
  required PatientsFactory factory,
  required ClockService clock,
  required PatientEntity patient,
  NationalIdPolicy? idPolicy,
  bool canMerge = false,
}) {
  final List<String> heard = factory.heardFromOptions?.call() ?? const <String>[];
  return showAppSideSheet<EditSheetResult>(
    context,
    width: AppSizes.sheetWide,
    builder: (_) => MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<PatientCubit>(create: (_) => factory.createPatientCubit()),
        BlocProvider<PhoneMatchesCubit>(
          create: (_) => factory.createPhoneMatchesCubit(exceptPatientId: patient.id),
        ),
        BlocProvider<SetGuardianCubit>(create: (_) => factory.createSetGuardianCubit()),
        BlocProvider<NationalIdMatchesCubit>(
          create: (_) => factory.createNationalIdMatchesCubit(exceptPatientId: patient.id),
        ),
      ],
      child: EditPatientSheet(
        patient: patient,
        clock: clock,
        idPolicy: idPolicy,
        canMerge: canMerge,
        heardFromOptions: heard,
      ),
    ),
  );
}

/// Edit a patient's basic details. Same rules and guidance as registration.
class EditPatientSheet extends StatefulWidget {
  const EditPatientSheet({
    required this.patient,
    required this.clock,
    this.idPolicy,
    this.canMerge = false,
    this.heardFromOptions = const <String>[],
    super.key,
  });

  final PatientEntity patient;
  final ClockService clock;
  final NationalIdPolicy? idPolicy;

  /// The clinic's answers for "How did you hear about us?"; empty hides the question.
  final List<String> heardFromOptions;
  final bool canMerge;

  @override
  State<EditPatientSheet> createState() => _EditPatientSheetState();
}

class _EditPatientSheetState extends State<EditPatientSheet> {
  late final EditPatientForm _form = EditPatientForm(widget.patient, widget.clock.now());
  final Map<String, String> _errors = <String, String>{};

  /// "Keep both" was chosen for this ID: stop asking until it changes.
  bool _keepBoth = false;
  String? _idWarning;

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
    setState(() => _errors[f.field] = f.messageKey.trMessage());
    _form.focus[f.field]?.requestFocus();
  }

  void _onNationalIdChanged(String raw) {
    _keepBoth = false;
    context.read<NationalIdMatchesCubit>().idChanged(raw);
    final NationalIdPolicy? policy = widget.idPolicy;
    if (policy == null || policy.mode == NationalIdMode.off) {
      return;
    }
    final NationalIdResult r = NationalIdCheck.check(raw, policy.rule, policy.mode);
    String? warning;
    if (r is NationalIdOk) {
      final Object? info = r.info;
      if (policy.isEgypt && info is EgyptianIdInfo) {
        _fillFromEgyptianId(info);
      }
    } else if (r is! NationalIdEmpty && policy.mode == NationalIdMode.loose) {
      warning = PatientsStrings.nationalIdWarn.tr(args: <String>[policy.label]);
    }
    setState(() => _idWarning = warning);
  }

  /// Fills birth date and gender from an Egyptian ID, only where the field is empty.
  void _fillFromEgyptianId(EgyptianIdInfo info) {
    var filled = false;
    if (_form.birth.text.trim().isEmpty && _form.age.text.trim().isEmpty) {
      _form.birthMode = BirthMode.date;
      _form.birth.text = DateInput.format(info.birthDate);
      filled = true;
    }
    if (_form.gender == null) {
      _form.gender = info.isMale ? PatientGender.male : PatientGender.female;
      filled = true;
    }
    if (filled) {
      AppToast.show(context, message: PatientsStrings.nationalIdFilled.tr());
    }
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
    if (_form.nationalId.text.trim().isNotEmpty && !_keepBoth) {
      final List<PatientSummaryEntity> same = await context.read<NationalIdMatchesCubit>().lookUp(
        _form.nationalId.text,
      );
      if (!mounted || same.isNotEmpty) {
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

  /// The patient is saved. The guardian is a separate, optional write: if it fails
  /// the patient stays saved, so we tell the user and still close.
  Future<void> _afterPatientSaved(PatientEntity saved) async {
    if (_form.guardianChanged) {
      final SetGuardianCubit cubit = context.read<SetGuardianCubit>();
      await cubit.save(_form.guardianParams());
      if (!mounted) {
        return;
      }
      final SetGuardianState g = cubit.state;
      if (g is FailureSetGuardianState) {
        AppToast.show(context, message: g.failure.messageKey.trMessage(), tone: AppTone.danger);
      }
    }
    if (mounted) {
      Navigator.of(context).pop(EditSheetResult.saved(saved));
    }
  }

  void _onState(BuildContext context, PatientState state) {
    if (state is SuccessUpdatePatientState) {
      _afterPatientSaved(state.patient);
    } else if (state is FailurePatientState) {
      final Failure f = state.failure;
      if (f is ValidationFailure) {
        _showError(f);
      } else {
        AppToast.show(context, message: f.messageKey.trMessage(), tone: AppTone.danger);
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
        final List<PatientSummaryEntity> idMatches = _keepBoth
            ? const <PatientSummaryEntity>[]
            : context.watch<NationalIdMatchesCubit>().state;
        final bool mustChoose = matches.isNotEmpty || idMatches.isNotEmpty;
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
              nationalIdLabel: widget.idPolicy?.label,
              nationalIdWarning: _idWarning,
              onNationalIdChanged: _onNationalIdChanged,
              heardField: widget.heardFromOptions.isEmpty
                  ? null
                  : AppSelect<String>(
                      key: const ValueKey<String>('edit_heard_from'),
                      items: <String>[
                        ...widget.heardFromOptions,
                        if (_form.heard != null && !widget.heardFromOptions.contains(_form.heard))
                          _form.heard!,
                      ],
                      labelOf: heardFromLabel,
                      value: _form.heard,
                      label: PatientsStrings.heardQuestion.tr(),
                      placeholder: PatientsStrings.heardNotAsked.tr(),
                      onChanged: (String v) => setState(() => _form.heard = v),
                    ),
              nationalIdMatches: idMatches.isEmpty
                  ? null
                  : NationalIdMatchesPanel(
                      matches: idMatches,
                      canMerge: widget.canMerge,
                      onOpen: (PatientSummaryEntity p) {
                        Navigator.of(context).pop(EditSheetResult.openExisting(p.id));
                      },
                      onKeepBoth: () => setState(() => _keepBoth = true),
                    ),
              phoneMatches: mustChoose
                  ? PhoneMatchesPanel(
                      matches: matches,
                      isSaving: saving,
                      onSamePerson: (PatientSummaryEntity p) {
                        Navigator.of(context).pop(EditSheetResult.openExisting(p.id));
                      },
                      onFamilyMember: (_) => _save(familyOfPatientId: matches.first.id),
                    )
                  : null,
            ),
          ),
        );
      },
    );
  }
}
