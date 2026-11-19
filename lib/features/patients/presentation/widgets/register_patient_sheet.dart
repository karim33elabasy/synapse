import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/draft_scope.dart';
import 'package:synapse/core/widgets/phone_country_button.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';
import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/phone_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/phone_matches_panel.dart';

/// How the register sheet ended.
class RegisterSheetResult {
  const RegisterSheetResult.registered(PatientEntity this.patient) : existingPatientId = null;
  const RegisterSheetResult.openExisting(String this.existingPatientId) : patient = null;

  /// A new patient was saved.
  final PatientEntity? patient;

  /// "Same person" was chosen: open this existing patient instead.
  final String? existingPatientId;
}

/// Opens the quick-register sheet. [factory] comes from the route.
Future<RegisterSheetResult?> showRegisterPatientSheet(
  BuildContext context, {
  required PatientsFactory factory,
  String? initialName,
  String? initialPhone,
}) {
  return showAppSideSheet<RegisterSheetResult>(
    context,
    builder: (_) => MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<PatientCubit>(create: (_) => factory.createPatientCubit()),
        BlocProvider<PhoneMatchesCubit>(create: (_) => factory.createPhoneMatchesCubit()),
      ],
      child: RegisterPatientSheet(initialName: initialName, initialPhone: initialPhone),
    ),
  );
}

/// Quick registration: name and phone only. Keyboard: Enter moves on and saves, Esc closes.
class RegisterPatientSheet extends StatefulWidget {
  const RegisterPatientSheet({this.initialName, this.initialPhone, super.key});

  final String? initialName;
  final String? initialPhone;

  @override
  State<RegisterPatientSheet> createState() => _RegisterPatientSheetState();
}

class _RegisterPatientSheetState extends State<RegisterPatientSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.initialPhone ?? '');
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  String? _nameError;
  String? _phoneError;

  @override
  void initState() {
    super.initState();
    if ((widget.initialPhone ?? '').isNotEmpty) {
      context.read<PhoneMatchesCubit>().lookUp(widget.initialPhone!);
    }
  }

  late final DraftHandle _draft = DraftHandle(
    hasContent: () => _isDirty,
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
    _name.dispose();
    _phone.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  bool get _isDirty => _name.text.trim().isNotEmpty || _phone.text.trim().isNotEmpty;

  /// Shows what is missing in plain words and moves to the first field with a problem.
  bool _validate() {
    final ValidationFailure? nameProblem = PatientValidators.name(_name.text);
    final ValidationFailure? phoneProblem = PatientValidators.phone(_phone.text);
    setState(() {
      _nameError = nameProblem?.messageKey.tr();
      _phoneError = phoneProblem?.messageKey.tr();
    });
    if (nameProblem != null) {
      _nameFocus.requestFocus();
      return false;
    }
    if (phoneProblem != null) {
      _phoneFocus.requestFocus();
      return false;
    }
    return true;
  }

  Future<void> _save() async {
    if (!_validate()) {
      return;
    }
    // Look up now, so a fast typist cannot skip the "same person?" question.
    final List<PatientSummaryEntity> matches = await context.read<PhoneMatchesCubit>().lookUp(
      _phone.text,
    );
    if (!mounted || matches.isNotEmpty) {
      return;
    }
    await context.read<PatientCubit>().register(
      RegisterPatientParams(fullName: _name.text, phoneInput: _phone.text),
    );
  }

  Future<void> _saveAsFamilyMember(List<PatientSummaryEntity> matches) async {
    if (!_validate()) {
      return;
    }
    final String typed = SearchNormalizer.normalize(_name.text);
    final bool sameName = matches.any(
      (PatientSummaryEntity p) => SearchNormalizer.normalize(p.fullName) == typed,
    );
    if (sameName) {
      final bool different = await showAppConfirm(
        context,
        title: PatientsStrings.sameNameTitle.tr(),
        body: PatientsStrings.sameNameBody.tr(),
        confirmLabel: PatientsStrings.sameNameConfirm.tr(),
        cancelLabel: PatientsStrings.cancel.tr(),
      );
      if (!different || !mounted) {
        return;
      }
    }
    await context.read<PatientCubit>().register(
      RegisterPatientParams(
        fullName: _name.text,
        phoneInput: _phone.text,
        familyOfPatientId: matches.first.id,
      ),
    );
  }

  Future<void> _close() async {
    if (_isDirty) {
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
    if (state is SuccessRegisterPatientState) {
      Navigator.of(context).pop(RegisterSheetResult.registered(state.patient));
    } else if (state is FailurePatientState) {
      final Failure f = state.failure;
      if (f is ValidationFailure) {
        setState(() {
          if (f.field == PatientFields.name) {
            _nameError = f.messageKey.tr();
            _nameFocus.requestFocus();
          } else {
            _phoneError = f.messageKey.tr();
            _phoneFocus.requestFocus();
          }
        });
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
        final List<PatientSummaryEntity> matches = context.watch<PhoneMatchesCubit>().state;
        final bool mustChoose = matches.isNotEmpty;
        return AppSideSheet(
          title: PatientsStrings.registerTitle.tr(),
          closeTooltip: PatientsStrings.close.tr(),
          onCloseRequested: _close,
          footer: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              AppButton(
                key: const ValueKey<String>('register_cancel'),
                label: PatientsStrings.cancel.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: _close,
              ),
              if (!mustChoose) ...<Widget>[
                const SizedBox(width: AppSizes.s8),
                AppButton(
                  key: const ValueKey<String>('register_save'),
                  label: PatientsStrings.save.tr(),
                  shortcutHint: 'Enter',
                  isLoading: saving,
                  disabledReason: LicenceStrings.readOnlySaveReason.tr(),
                  onPressed: LicenceWriteScope.canWrite(context) ? _save : null,
                ),
              ],
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppTextField(
                key: const ValueKey<String>('register_name'),
                controller: _name,
                focusNode: _nameFocus,
                autofocus: true,
                label: PatientsStrings.nameLabel.tr(),
                hint: PatientsStrings.nameHint.tr(),
                help: PatientsStrings.nameHelp.tr(),
                errorText: _nameError,
                maxLength: PatientValidators.nameMax,
                onChanged: (_) {
                  if (_nameError != null) {
                    setState(() => _nameError = null);
                  }
                },
                onSubmitted: (_) => _phoneFocus.requestFocus(),
              ),
              const SizedBox(height: AppSizes.s16),
              AppTextField(
                key: const ValueKey<String>('register_phone'),
                controller: _phone,
                focusNode: _phoneFocus,
                kind: AppTextFieldKind.phone,
                label: PatientsStrings.phoneLabel.tr(),
                hint: PatientsStrings.phoneHint.tr(),
                help: PatientsStrings.phoneHelp.tr(),
                errorText: _phoneError,
                suffix: PhoneCountryButton(
                  controller: _phone,
                  onChanged: (String v) => context.read<PhoneMatchesCubit>().phoneChanged(v),
                ),
                textInputAction: TextInputAction.done,
                onChanged: (String v) {
                  if (_phoneError != null) {
                    setState(() => _phoneError = null);
                  }
                  context.read<PhoneMatchesCubit>().phoneChanged(v);
                },
                onSubmitted: (_) => mustChoose ? null : _save(),
              ),
              if (mustChoose) ...<Widget>[
                const SizedBox(height: AppSizes.s16),
                PhoneMatchesPanel(
                  matches: matches,
                  isSaving: saving,
                  onSamePerson: (PatientSummaryEntity p) {
                    Navigator.of(context).pop(RegisterSheetResult.openExisting(p.id));
                  },
                  onFamilyMember: () => _saveAsFamilyMember(matches),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
