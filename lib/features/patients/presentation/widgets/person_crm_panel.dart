import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/domain/entities/phone_person.dart';
import 'package:synapse/features/patients/presentation/manager/person_crm_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/journeys_section.dart';
import 'package:synapse/features/patients/presentation/widgets/lead_folds_section.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';

/// The person model on a profile (specs/031): the stage set by hand, "who is this?" for someone who wrote from a
/// known number under another name, and the person's numbers with the people on them. Gives itself its cubits.
class PersonCrmPanel extends StatefulWidget {
  const PersonCrmPanel({
    required this.patient,
    required this.createCrm,
    required this.createPeople,
    required this.canEdit,
    this.onMerge,
    super.key,
  });

  final PatientEntity patient;
  final PersonCrmCubit Function() createCrm;
  final PhonePeopleCubit Function() createPeople;

  /// `patients.edit` and the licence allows writing.
  final bool canEdit;

  /// Opens the merge sheet on this person and [other] ("same person"); null without `patients.merge`.
  final ValueChanged<PatientSummaryEntity>? onMerge;

  @override
  State<PersonCrmPanel> createState() => _PersonCrmPanelState();
}

class _PersonCrmPanelState extends State<PersonCrmPanel> {
  late final PersonCrmCubit _crm = widget.createCrm();
  late final PhonePeopleCubit _people = widget.createPeople();

  @override
  void initState() {
    super.initState();
    _people.watch(widget.patient.phone);
  }

  @override
  void didUpdateWidget(PersonCrmPanel old) {
    super.didUpdateWidget(old);
    _people.watch(widget.patient.phone);
  }

  @override
  void dispose() {
    unawaited(_crm.close());
    unawaited(_people.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<PersonCrmCubit>.value(value: _crm),
        BlocProvider<PhonePeopleCubit>.value(value: _people),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (widget.canEdit) _StageActions(patient: widget.patient),
          if (widget.patient.phoneRelation == PhoneRelation.unknown)
            _WhoIsThis(patient: widget.patient, canEdit: widget.canEdit, onMerge: widget.onMerge),
          const SizedBox(height: AppSizes.s16),
          PersonPhonesSection(patient: widget.patient, canEdit: widget.canEdit),
          if (widget.onMerge != null && widget.canEdit)
            LeadFoldsSection(patientId: widget.patient.id),
        ],
      ),
    );
  }
}

/// Waits for [pending], then reports it (when the screen is still there).
Future<void> _act(
  BuildContext context,
  Future<Failure?> pending, {
  required String done,
  String? offline,
}) async {
  final Failure? f = await pending;
  if (!context.mounted) {
    return;
  }
  _report(context, f, done: done, offline: offline);
}

/// Shows what a failed call means: "needs the internet" or the failure's own words.
void _report(BuildContext context, Failure? f, {required String done, String? offline}) {
  if (!context.mounted) {
    return;
  }
  if (f == null) {
    AppToast.show(context, message: done.tr(), tone: AppTone.success);
    return;
  }
  AppToast.show(
    context,
    message: f is NeedsInternetFailure && offline != null ? offline.tr() : f.messageKey.tr(),
    tone: AppTone.danger,
  );
}

class _StageActions extends StatelessWidget {
  const _StageActions({required this.patient});

  final PatientEntity patient;

  @override
  Widget build(BuildContext context) {
    final PersonCrmCubit crm = context.read<PersonCrmCubit>();
    final bool busy = context.watch<PersonCrmCubit>().state;
    final PersonStage s = patient.stage;
    final bool open =
        s == PersonStage.newLead || s == PersonStage.contacted || s == PersonStage.dormant;
    final List<Widget> buttons = <Widget>[
      if (patient.stageManual != null)
        AppButton(
          key: const ValueKey<String>('stage_clear'),
          label: PatientsStrings.stageClearManual.tr(),
          variant: AppButtonVariant.ghost,
          isLoading: busy,
          onPressed: () => unawaited(
            _act(context, crm.clearManual(patient.id), done: PatientsStrings.stageSaved),
          ),
        ),
      if (s == PersonStage.newLead)
        AppButton(
          key: const ValueKey<String>('stage_contacted'),
          label: PatientsStrings.stageMarkContacted.tr(),
          variant: AppButtonVariant.secondary,
          icon: AppIcons.phone,
          isLoading: busy,
          onPressed: () => unawaited(
            _act(context, crm.markContacted(patient.id), done: PatientsStrings.stageSaved),
          ),
        ),
      if (open || s == PersonStage.booked)
        AppButton(
          key: const ValueKey<String>('stage_lost'),
          label: PatientsStrings.stageMarkLost.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: busy ? null : () => unawaited(showMarkLostDialog(context, crm, patient)),
        ),
    ];
    if (buttons.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
      child: Wrap(spacing: AppSizes.s8, runSpacing: AppSizes.s8, children: buttons),
    );
  }
}

/// "Not interested": a reason (the journeys' short list) and a note; online, audited.
Future<void> showMarkLostDialog(
  BuildContext context,
  PersonCrmCubit crm,
  PatientEntity patient,
) async {
  await showAppDialog<void>(
    context,
    builder: (_) => BlocProvider<PersonCrmCubit>.value(
      value: crm,
      child: _MarkLostDialog(patient: patient),
    ),
  );
}

class _MarkLostDialog extends StatefulWidget {
  const _MarkLostDialog({required this.patient});

  final PatientEntity patient;

  @override
  State<_MarkLostDialog> createState() => _MarkLostDialogState();
}

class _MarkLostDialogState extends State<_MarkLostDialog> {
  JourneyLostReason? _reason;
  final TextEditingController _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final JourneyLostReason? r = _reason;
    if (r == null) {
      return;
    }
    final Failure? f = await context.read<PersonCrmCubit>().markLost(
      widget.patient.id,
      reason: r.value,
      note: _note.text,
    );
    if (!mounted) {
      return;
    }
    _report(context, f, done: PatientsStrings.stageSaved);
    if (f == null) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool busy = context.watch<PersonCrmCubit>().state;
    return AppDialog(
      title: PatientsStrings.stageLostTitle.tr(args: <String>[widget.patient.fullName]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(
            PatientsStrings.stageLostBody.tr(),
            style: context.type.body.copyWith(color: context.colors.textSecondary),
          ),
          AppSelect<JourneyLostReason>(
            key: const ValueKey<String>('stage_lost_reason'),
            items: JourneyLostReason.values,
            labelOf: (JourneyLostReason r) => lostReasonLabel(r).tr(),
            value: _reason,
            label: GrowthStrings.lostReasonLabel.tr(),
            placeholder: GrowthStrings.lostReasonLabel.tr(),
            onChanged: (JourneyLostReason r) => setState(() => _reason = r),
          ),
          AppTextField(
            key: const ValueKey<String>('stage_lost_note'),
            controller: _note,
            label: PatientsStrings.stageNoteLabel.tr(),
            maxLength: 300,
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('stage_lost_save'),
          label: CommonStrings.save.tr(),
          isLoading: busy,
          disabledReason: _reason == null ? GrowthStrings.lostNeedReason.tr() : null,
          onPressed: _reason == null ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

/// Someone wrote from a known number under another name: the same person (merge), or who on that number.
class _WhoIsThis extends StatelessWidget {
  const _WhoIsThis({required this.patient, required this.canEdit, this.onMerge});

  final PatientEntity patient;
  final bool canEdit;
  final ValueChanged<PatientSummaryEntity>? onMerge;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final StreamState<List<PhonePerson>> st = context.watch<PhonePeopleCubit>().state;
    final List<PhonePerson> people = st is SuccessStreamState<List<PhonePerson>>
        ? st.data
        : const <PhonePerson>[];
    PhonePerson? owner;
    for (final PhonePerson p in people) {
      if (p.isOwner && p.id != patient.id) {
        owner = p;
      }
    }
    if (owner == null) {
      return const SizedBox.shrink();
    }
    final PhonePerson o = owner;
    final PersonCrmCubit crm = context.read<PersonCrmCubit>();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      child: Container(
        key: const ValueKey<String>('who_is_this'),
        padding: const EdgeInsets.all(AppSizes.s16),
        decoration: BoxDecoration(
          color: c.warningSoft,
          borderRadius: BorderRadius.circular(AppSizes.rLg),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            Text(
              PatientsStrings.askTitle.tr(),
              style: context.type.bodyStrong.copyWith(color: c.textPrimary),
            ),
            Text(
              PatientsStrings.askBody.tr(args: <String>[patient.fullName, o.name]),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
            if (canEdit)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (onMerge != null)
                    AppButton(
                      key: const ValueKey<String>('ask_same'),
                      label: PatientsStrings.askSame.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => onMerge!(
                        PatientSummaryEntity(
                          id: o.id,
                          code: o.code,
                          fullName: o.name,
                          phone: patient.phone,
                          updatedAt: patient.updatedAt,
                        ),
                      ),
                    ),
                  SizedBox(
                    width: 260,
                    child: AppSelect<PhoneRelation>(
                      key: const ValueKey<String>('ask_relation'),
                      items: PhoneRelation.choices,
                      labelOf: (PhoneRelation r) => phoneRelationLabel(r).tr(),
                      value: null,
                      placeholder: PatientsStrings.askFamily.tr(args: <String>[o.name]),
                      onChanged: (PhoneRelation r) => unawaited(
                        _act(
                          context,
                          crm.setRelation(patient.id, r),
                          done: PatientsStrings.stageSaved,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

/// The person's numbers (own, or through the number's primary owner with the relation) and the people on the
/// main number, owner first. Changing the owner is one action (online, audited).
class PersonPhonesSection extends StatelessWidget {
  const PersonPhonesSection({required this.patient, required this.canEdit, super.key});

  final PatientEntity patient;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    PhonePeopleCubit? peopleCubit;
    try {
      peopleCubit = context.watch<PhonePeopleCubit>();
    } on Object {
      return const SizedBox.shrink();
    }
    final StreamState<List<PhonePerson>> st = peopleCubit.state;
    final List<PhonePerson> people = st is SuccessStreamState<List<PhonePerson>>
        ? st.data
        : const <PhonePerson>[];
    PhonePerson? owner;
    for (final PhonePerson p in people) {
      if (p.isOwner) {
        owner = p;
      }
    }
    final bool through = owner != null && owner.id != patient.id;
    final PhoneRelation rel = patient.phoneRelation ?? PhoneRelation.other;
    final bool secondPreferred = patient.phonePreferred == 'phone2' && patient.phone2 != null;
    final PersonCrmCubit crm = context.read<PersonCrmCubit>();

    Widget line(String phone, String how, {required bool preferred, required bool second}) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
        child: Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: <Widget>[
            AppPhoneText(phone, style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
            Text(how, style: context.type.caption.copyWith(color: c.textSecondary)),
            if (preferred && patient.phone2 != null)
              AppStatusChip(label: PatientsStrings.phonesPreferred.tr(), tone: AppTone.primary),
            if (!preferred && canEdit)
              AppButton(
                key: ValueKey<String>('phone_prefer_${second ? 2 : 1}'),
                label: PatientsStrings.phonesMakePreferred.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => unawaited(
                  _act(
                    context,
                    crm.setPreferred(patient.id, second: second),
                    done: PatientsStrings.stageSaved,
                  ),
                ),
              ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
      child: AppSection(
        key: const ValueKey<String>('person_phones'),
        title: PatientsStrings.phonesTitle.tr(),
        icon: AppIcons.phone,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (patient.phone.isNotEmpty)
              line(
                patient.phone,
                through
                    ? PatientsStrings.phonesThrough.tr(
                        args: <String>[owner.name, phoneRelationLabel(rel).tr()],
                      )
                    : PatientsStrings.phonesOwn.tr(),
                preferred: !secondPreferred,
                second: false,
              ),
            if (patient.phone2 != null)
              line(
                patient.phone2!,
                PatientsStrings.phonesOwn.tr(),
                preferred: secondPreferred,
                second: true,
              ),
            if (people.length > 1) ...<Widget>[
              const SizedBox(height: AppSizes.s8),
              Text(
                PatientsStrings.phonesPeople.tr(),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: AppSizes.s4),
              for (final PhonePerson p in people)
                _PersonOnNumber(person: p, phone: patient.phone, canEdit: canEdit, owner: owner),
            ],
          ],
        ),
      ),
    );
  }
}

class _PersonOnNumber extends StatelessWidget {
  const _PersonOnNumber({
    required this.person,
    required this.phone,
    required this.canEdit,
    required this.owner,
  });

  final PhonePerson person;
  final String phone;
  final bool canEdit;
  final PhonePerson? owner;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final PhoneRelation? r = person.relation;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4),
      child: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          AppButton(
            key: ValueKey<String>('phone_person_${person.id}'),
            label: person.name,
            variant: AppButtonVariant.ghost,
            onPressed: () => context.go(AppRoutes.patient(person.id)),
          ),
          if (person.isOwner)
            AppStatusChip(
              label: PatientsStrings.phonesOwnerBadge.tr(),
              tone: AppTone.info,
              icon: AppIcons.phone,
            )
          else if (r != null)
            Text(
              phoneRelationLabel(r).tr(),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          PersonStageChip(stage: person.stage),
          if (canEdit && !person.isOwner && !person.isSecondNumber)
            AppButton(
              key: ValueKey<String>('phone_make_owner_${person.id}'),
              label: PatientsStrings.phonesMakeOwner.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => unawaited(
                showMakeOwnerDialog(
                  context,
                  context.read<PersonCrmCubit>(),
                  person: person,
                  phone: phone,
                  owner: owner,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// "Who holds this number now?": the same family (the old owner keeps it, reached through the new one), or the
/// number changed hands (everyone else loses it). Online.
Future<void> showMakeOwnerDialog(
  BuildContext context,
  PersonCrmCubit crm, {
  required PhonePerson person,
  required String phone,
  PhonePerson? owner,
}) async {
  await showAppDialog<void>(
    context,
    builder: (_) => BlocProvider<PersonCrmCubit>.value(
      value: crm,
      child: _MakeOwnerDialog(person: person, phone: phone, owner: owner),
    ),
  );
}

class _MakeOwnerDialog extends StatefulWidget {
  const _MakeOwnerDialog({required this.person, required this.phone, this.owner});

  final PhonePerson person;
  final String phone;
  final PhonePerson? owner;

  @override
  State<_MakeOwnerDialog> createState() => _MakeOwnerDialogState();
}

class _MakeOwnerDialogState extends State<_MakeOwnerDialog> {
  bool _changedHands = false;
  PhoneRelation _old = PhoneRelation.other;

  Future<void> _save() async {
    final Failure? f = await context.read<PersonCrmCubit>().makeOwner(
      widget.person.id,
      widget.phone,
      changedHands: _changedHands,
      oldRelation: _old,
    );
    if (!mounted) {
      return;
    }
    _report(
      context,
      f,
      done: PatientsStrings.phonesOwnerSaved,
      offline: PatientsStrings.phonesNeedsInternet,
    );
    if (f == null) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool busy = context.watch<PersonCrmCubit>().state;
    final PhonePerson? owner = widget.owner;
    return AppDialog(
      title: PatientsStrings.phonesOwnerTitle.tr(args: <String>[widget.phone]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<bool>(
            value: _changedHands,
            onChanged: (bool v) => setState(() => _changedHands = v),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: PatientsStrings.phonesOwnerFamily.tr()),
              AppSegment<bool>(value: true, label: PatientsStrings.phonesOwnerChanged.tr()),
            ],
          ),
          if (!_changedHands && owner != null)
            AppSelect<PhoneRelation>(
              key: const ValueKey<String>('owner_old_relation'),
              items: PhoneRelation.choices,
              labelOf: (PhoneRelation r) => phoneRelationLabel(r).tr(),
              value: _old,
              label: PatientsStrings.phonesOldRelation.tr(args: <String>[owner.name]),
              placeholder: PatientsStrings.relOther.tr(),
              onChanged: (PhoneRelation r) => setState(() => _old = r),
            ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('owner_save'),
          label: PatientsStrings.phonesMakeOwner.tr(),
          isLoading: busy,
          onPressed: () => unawaited(_save()),
        ),
      ],
    );
  }
}
