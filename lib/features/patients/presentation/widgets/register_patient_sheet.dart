import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/region/national_id_check.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/tts/data/name_gender_guess.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/draft_scope.dart';
import 'package:synapse/core/widgets/phone_country_button.dart';
import 'package:synapse/features/patients/domain/entities/lead_match.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/validators/patient_validators.dart';
import 'package:synapse/features/patients/presentation/manager/lead_match_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/name_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/phone_matches_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_sheet.dart'
    show NationalIdPolicy;
import 'package:synapse/features/patients/presentation/widgets/lead_match_panel.dart';
import 'package:synapse/features/patients/presentation/widgets/name_matches_panel.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_filter_labels.dart'
    show heardFromLabel;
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
  String? leadId,
  String source = 'walk_in',
}) {
  final LeadMatchCubit Function()? leads = factory.createLeadMatchCubit;
  return showAppSideSheet<RegisterSheetResult>(
    context,
    builder: (_) => MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<PatientCubit>(create: (_) => factory.createPatientCubit()),
        BlocProvider<PhoneMatchesCubit>(create: (_) => factory.createPhoneMatchesCubit()),
        if (leads != null) BlocProvider<LeadMatchCubit>(create: (_) => leads()),
        if (factory.createNameMatchesCubit != null)
          BlocProvider<NameMatchesCubit>(create: (_) => factory.createNameMatchesCubit!()),
      ],
      child: RegisterPatientSheet(
        idPolicy: factory.nationalIdPolicy?.call(context),
        heardFromOptions: source == 'walk_in'
            ? (factory.heardFromOptions?.call() ?? const <String>[])
            : const <String>[],
        initialName: initialName,
        initialPhone: initialPhone,
        leadId: leadId,
        source: source,
      ),
    ),
  );
}

/// Quick registration: name and phone only. Keyboard: Enter moves on and saves, Esc closes.
///
/// Leads (specs/016 US2): the same phone as a lead shows a banner and links them on save; with no
/// phone match, people who wrote in the last 30 days with a similar name are offered as "Is this the
/// same person?". A link is queued with the registration and reaches the clinic once online.
class RegisterPatientSheet extends StatefulWidget {
  const RegisterPatientSheet({
    this.initialName,
    this.initialPhone,
    this.leadId,
    this.source = 'walk_in',
    this.idPolicy,
    this.heardFromOptions = const <String>[],
    super.key,
  });

  /// The clinic's ID policy: with Required the sheet asks for the ID number too.
  final NationalIdPolicy? idPolicy;

  /// The answers of "How did you hear about us?" (the clinic's list); empty: the question is not asked.
  final List<String> heardFromOptions;

  /// `contacts.source` of the new person (see [RegisterPatientParams.source]).
  final String source;

  final String? initialName;
  final String? initialPhone;

  /// Opened from a lead (the Inbox's **Register as patient**): that lead is linked on save.
  final String? leadId;

  @override
  State<RegisterPatientSheet> createState() => _RegisterPatientSheetState();
}

class _RegisterPatientSheetState extends State<RegisterPatientSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName ?? '');
  late final TextEditingController _phone = TextEditingController(text: widget.initialPhone ?? '');
  final TextEditingController _nationalId = TextEditingController();
  String? _idError;
  String? _heard;
  final FocusNode _nameFocus = FocusNode();
  final FocusNode _phoneFocus = FocusNode();
  String? _nameError;
  String? _phoneError;

  /// «أستاذ / أستاذة» (review A item 12): pre-selected from the first name until reception picks one.
  PatientGender? _gender;
  bool _genderPicked = false;
  bool _genderGuessed = false;

  Future<void> _guessGender() async {
    if (_genderPicked) {
      return;
    }
    final String typed = _name.text;
    final PatientGender? g = await NameGenderGuess.of(typed);
    if (mounted && !_genderPicked && _name.text == typed) {
      setState(() {
        _gender = g;
        _genderGuessed = g != null;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    if ((widget.initialName ?? '').isNotEmpty) {
      unawaited(_guessGender());
    }
    if ((widget.initialPhone ?? '').isNotEmpty) {
      context.read<PhoneMatchesCubit>().lookUp(widget.initialPhone!);
      _leads?.lookUpPhone(widget.initialPhone!);
    }
  }

  /// The similar-name check; absent where it is not set up.
  NameMatchesCubit? get _names {
    try {
      return context.read<NameMatchesCubit>();
    } on Object {
      return null;
    }
  }

  /// "Create anyway" was chosen (or Save was pressed again with the warning in view).
  bool _nameAck = false;

  /// Save was pressed once with the similar-name panel in view.
  bool _nameWarned = false;

  /// The lead check; absent where the growth part is not set up.
  LeadMatchCubit? get _leads {
    try {
      return context.read<LeadMatchCubit>();
    } on Object {
      return null;
    }
  }

  /// The lead this patient is, as known now: the one the sheet was opened from, else the lead on
  /// the phone.
  String? get _knownLead => widget.leadId ?? _leads?.state.onPhone?.id;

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
    _nationalId.dispose();
    _nameFocus.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  bool get _isDirty => _name.text.trim().isNotEmpty || _phone.text.trim().isNotEmpty;

  /// Shows what is missing in plain words and moves to the first field with a problem.
  bool get _asksId => widget.idPolicy?.mode == NationalIdMode.required;

  bool _validate() {
    final ValidationFailure? nameProblem = PatientValidators.name(_name.text);
    final ValidationFailure? phoneProblem = PatientValidators.phone(_phone.text);
    final NationalIdPolicy? policy = widget.idPolicy;
    String? idProblem;
    if (_asksId && policy != null) {
      final NationalIdResult r = NationalIdCheck.check(_nationalId.text, policy.rule, policy.mode);
      if (r is NationalIdEmpty) {
        idProblem = PatientsStrings.nationalIdRequired.tr();
      } else if (r is! NationalIdOk) {
        idProblem = PatientsStrings.nationalIdBad.tr();
      }
    }
    setState(() {
      _nameError = nameProblem?.messageKey.trMessage();
      _phoneError = phoneProblem?.messageKey.trMessage();
      _idError = idProblem;
    });
    if (nameProblem != null) {
      _nameFocus.requestFocus();
      return false;
    }
    if (phoneProblem != null) {
      _phoneFocus.requestFocus();
      return false;
    }
    return idProblem == null;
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
    // A similar name only warns: its panel is already on screen (worked out while typing); the first Save with
    // the panel in view leaves it there, a second Save (or "Create anyway") goes on.
    final NameMatchesCubit? names = _names;
    if (names != null && !_nameAck && !_nameWarned && names.state.isNotEmpty) {
      _nameWarned = true;
      AppToast.show(context, message: PatientsStrings.nameMatchSaveAgain.tr(), tone: AppTone.info);
      return;
    }
    final LeadMatchCubit? leads = _leads;
    String? lead = widget.leadId;
    if (lead == null && leads != null) {
      final LeadMatch? onPhone = await leads.lookUpPhone(_phone.text);
      if (!mounted) {
        return;
      }
      if (onPhone != null) {
        // Never absorb a conversation silently: say whose it is and when, and let reception choose.
        lead = await _confirmLink(onPhone);
        if (!mounted) {
          return;
        }
        await _register(lead);
        return;
      }
      if (!leads.state.declined) {
        // No phone match: ask about similar names first (answered with Yes, link / No).
        final bool asked = (await leads.similar(_name.text)).isNotEmpty;
        if (!mounted || asked) {
          return;
        }
      }
    }
    await _register(lead);
  }

  /// "This number already has a conversation: link it to this patient?" Returns the lead to link,
  /// or null for "Keep separate" (also when the question is dismissed: nothing is joined by accident).
  Future<String?> _confirmLink(LeadMatch lead) async {
    final String lang = Localizations.localeOf(context).languageCode;
    final DateTime? at = lead.wroteAt;
    final bool link = await showAppConfirm(
      context,
      title: InboxStrings.registerLinkTitle.tr(),
      body: InboxStrings.registerLinkBody.tr(
        args: <String>[lead.name, at == null ? '-' : AppFormat.date(at.toLocal(), lang)],
      ),
      confirmLabel: InboxStrings.registerLinkYes.tr(),
      cancelLabel: InboxStrings.registerLinkKeep.tr(),
    );
    if (!link) {
      _leads?.decline();
    }
    return link ? lead.id : null;
  }

  /// The lead to link for the family / number-changed-hands paths: the one the sheet was opened
  /// from, else the one on the phone after the same question.
  Future<String?> _leadForOtherPaths() async {
    if (widget.leadId != null) {
      return widget.leadId;
    }
    final LeadMatch? onPhone = _leads?.state.onPhone;
    return onPhone == null ? null : _confirmLink(onPhone);
  }

  Future<void> _register(String? leadId) => context.read<PatientCubit>().register(
    RegisterPatientParams(
      source: _heard ?? widget.source,
      nationalId: _asksId ? _nationalId.text : null,
      fullName: _name.text,
      phoneInput: _phone.text,
      linkLeadId: leadId,
      gender: _gender,
    ),
  );

  Future<void> _notSame() async {
    _leads?.decline();
    await _register(_knownLead);
  }

  Future<void> _saveAsFamilyMember(
    List<PatientSummaryEntity> matches,
    PhoneRelation relation,
  ) async {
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
    final String? lead = await _leadForOtherPaths();
    if (!mounted) {
      return;
    }
    await context.read<PatientCubit>().register(
      RegisterPatientParams(
        source: _heard ?? widget.source,
        nationalId: _asksId ? _nationalId.text : null,
        fullName: _name.text,
        phoneInput: _phone.text,
        familyOfPatientId: matches.first.id,
        linkLeadId: lead,
        gender: _gender,
        phoneRelation: relation,
      ),
    );
  }

  /// The number changed hands: the new person owns it, the people on it lose it (specs/031).
  Future<void> _saveTakingNumber() async {
    final String? lead = await _leadForOtherPaths();
    if (!mounted) {
      return;
    }
    await context.read<PatientCubit>().register(
      RegisterPatientParams(
        source: _heard ?? widget.source,
        nationalId: _asksId ? _nationalId.text : null,
        fullName: _name.text,
        phoneInput: _phone.text,
        linkLeadId: lead,
        gender: _gender,
        takeNumber: true,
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
            _nameError = f.messageKey.trMessage();
            _nameFocus.requestFocus();
          } else if (f.field == PatientFields.nationalId) {
            _idError = f.messageKey.trMessage();
          } else {
            _phoneError = f.messageKey.trMessage();
            _phoneFocus.requestFocus();
          }
        });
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
        final List<PatientSummaryEntity> matches = context.watch<PhoneMatchesCubit>().state;
        final LeadMatchState leads = _leads == null
            ? const LeadMatchState()
            : context.watch<LeadMatchCubit>().state;
        final List<PatientSummaryEntity> similarNames = _names == null
            ? const <PatientSummaryEntity>[]
            : context
                  .watch<NameMatchesCubit>()
                  .state
                  .where(
                    (PatientSummaryEntity p) =>
                        !matches.any((PatientSummaryEntity m) => m.id == p.id),
                  )
                  .toList(growable: false);
        final bool mustChoose = matches.isNotEmpty || (leads.asking && leads.onPhone == null);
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
                  _leads?.nameChanged();
                  _nameAck = false;
                  _nameWarned = false;
                  _names?.nameChanged(_name.text);
                  unawaited(_guessGender());
                },
                onSubmitted: (_) => _phoneFocus.requestFocus(),
              ),
              const SizedBox(height: AppSizes.s16),
              AppSegmented<PatientGender?>(
                key: const ValueKey<String>('register_gender'),
                label: PatientsStrings.addressAs.tr(),
                description: _genderGuessed && !_genderPicked
                    ? PatientsStrings.addressGuessed.tr()
                    : null,
                value: _gender,
                onChanged: (PatientGender? g) => setState(() {
                  _gender = g;
                  _genderPicked = true;
                }),
                segments: <AppSegment<PatientGender?>>[
                  AppSegment<PatientGender?>(
                    value: PatientGender.male,
                    label: PatientsStrings.addressMr.tr(),
                  ),
                  AppSegment<PatientGender?>(
                    value: PatientGender.female,
                    label: PatientsStrings.addressMs.tr(),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.s16),
              AppTextField(
                key: const ValueKey<String>('register_phone'),
                controller: _phone,
                focusNode: _phoneFocus,
                kind: AppTextFieldKind.phone,
                label: PatientsStrings.phoneLabel.tr(),
                hint: PatientsStrings.phoneHint.trMessage(),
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
                  _leads?.phoneChanged(v);
                },
                onSubmitted: (_) => mustChoose ? null : _save(),
              ),
              if (_asksId) ...<Widget>[
                const SizedBox(height: AppSizes.s16),
                AppTextField(
                  key: const ValueKey<String>('register_national_id'),
                  controller: _nationalId,
                  label: widget.idPolicy?.label ?? PatientsStrings.nationalId.tr(),
                  help: PatientsStrings.nationalIdHelp.tr(),
                  errorText: _idError,
                  ltr: true,
                  maxLength: PatientValidators.nationalIdMax,
                  onChanged: (_) {
                    if (_idError != null) {
                      setState(() => _idError = null);
                    }
                  },
                  onSubmitted: (_) => mustChoose ? null : _save(),
                ),
              ],
              if (widget.heardFromOptions.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSizes.s16),
                AppSelect<String>(
                  key: const ValueKey<String>('register_heard_from'),
                  items: widget.heardFromOptions,
                  labelOf: heardFromLabel,
                  value: _heard,
                  label: PatientsStrings.heardQuestion.tr(),
                  placeholder: PatientsStrings.heardNotAsked.tr(),
                  onChanged: (String v) => setState(() => _heard = v),
                ),
              ],
              if (leads.onPhone != null) ...<Widget>[
                const SizedBox(height: AppSizes.s16),
                LeadLinkBanner(lead: leads.onPhone!),
              ],
              if (matches.isEmpty && leads.asking && leads.onPhone == null) ...<Widget>[
                const SizedBox(height: AppSizes.s16),
                SimilarLeadsPanel(
                  candidates: leads.candidates,
                  isSaving: saving,
                  onLink: (LeadMatch l) => _register(l.id),
                  onNo: _notSame,
                ),
              ],
              if (similarNames.isNotEmpty && matches.isEmpty && !_nameAck) ...<Widget>[
                const SizedBox(height: AppSizes.s16),
                NameMatchesPanel(
                  matches: similarNames,
                  isSaving: saving,
                  onOpen: (PatientSummaryEntity p) {
                    Navigator.of(context).pop(RegisterSheetResult.openExisting(p.id));
                  },
                  onCreateAnyway: () {
                    setState(() => _nameAck = true);
                    unawaited(_save());
                  },
                ),
              ],
              if (matches.isNotEmpty) ...<Widget>[
                const SizedBox(height: AppSizes.s16),
                PhoneMatchesPanel(
                  matches: matches,
                  isSaving: saving,
                  onSamePerson: (PatientSummaryEntity p) {
                    Navigator.of(context).pop(RegisterSheetResult.openExisting(p.id));
                  },
                  onFamilyMember: (PhoneRelation r) => _saveAsFamilyMember(matches, r),
                  onChangedHands: () => _saveTakingNumber(),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
