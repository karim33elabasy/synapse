import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/journey.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/params/journey_params.dart';
import 'package:synapse/features/patients/domain/repo/journeys_repo.dart';
import 'package:synapse/features/patients/domain/usecases/journey_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/journeys_cubit.dart';

/// The word of a stage.
String journeyStageLabel(JourneyStage s) => switch (s) {
  JourneyStage.lead => InboxStrings.journeyStageLead,
  JourneyStage.booked => InboxStrings.journeyStageBooked,
  JourneyStage.attended => InboxStrings.journeyStageAttended,
  JourneyStage.plan => InboxStrings.journeyStagePlan,
  JourneyStage.completed => InboxStrings.journeyStageCompleted,
  JourneyStage.returned => InboxStrings.journeyStageReturned,
  JourneyStage.lost => InboxStrings.journeyStageLost,
}.tr();

AppTone _tone(JourneyStage s) => switch (s) {
  JourneyStage.lead => AppTone.info,
  JourneyStage.booked || JourneyStage.attended || JourneyStage.plan => AppTone.primary,
  JourneyStage.completed || JourneyStage.returned => AppTone.success,
  JourneyStage.lost => AppTone.neutral,
};

/// A dialog's answer: `true` when saved, a [Failure] when the save failed, null when closed.
void _toast(BuildContext context, Object? result) {
  if (!context.mounted || result == null) {
    return;
  }
  final Failure? f = result is Failure ? result : null;
  AppToast.show(
    context,
    message: f == null ? InboxStrings.journeySaved.tr() : f.messageKey.tr(),
    tone: f == null ? AppTone.success : AppTone.danger,
  );
}

/// "+ New journey": a specialty or a service of the clinic, or a few words.
Future<void> showNewJourneyDialog(
  BuildContext context, {
  required JourneysCubit cubit,
  required String contactId,
}) async {
  final JourneySubjects subjects = await cubit.subjects();
  if (!context.mounted) {
    return;
  }
  final Object? r = await showAppDialog<Object>(
    context,
    builder: (BuildContext d) =>
        _NewJourneyDialog(cubit: cubit, contactId: contactId, subjects: subjects),
  );
  if (context.mounted) {
    _toast(context, r);
  }
}

/// "Change stage", and the reason when the journey is lost.
Future<void> showJourneyStageDialog(
  BuildContext context, {
  required JourneysCubit cubit,
  required JourneyEntity journey,
}) async {
  final Object? r = await showAppDialog<Object>(
    context,
    builder: (BuildContext d) => _StageDialog(cubit: cubit, journey: journey),
  );
  if (context.mounted) {
    _toast(context, r);
  }
}

/// The profile's "Journeys" (specs/016 "Section Journeys"): each need with its stage, **+ New**.
/// Shows nothing when the route gives no [JourneysCubit].
class PatientJourneysSection extends StatelessWidget {
  const PatientJourneysSection({required this.contactId, required this.canEdit, super.key});

  final String contactId;

  /// May open and move journeys (`patients.edit`).
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final JourneysCubit? cubit = _maybe(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
      child: AppSection(
        title: InboxStrings.journeyTitle.tr(),
        icon: AppIcons.pulse,
        action: canEdit
            ? AppButton(
                key: const ValueKey<String>('journey_new'),
                label: InboxStrings.journeyNew.tr(),
                variant: AppButtonVariant.soft,
                onPressed: () =>
                    unawaited(showNewJourneyDialog(context, cubit: cubit, contactId: contactId)),
              )
            : null,
        child: JourneysList(contactId: contactId, canEdit: canEdit),
      ),
    );
  }

  static JourneysCubit? _maybe(BuildContext context) {
    try {
      return BlocProvider.of<JourneysCubit>(context);
    } on Object {
      return null;
    }
  }
}

/// The journeys of one person as rows: subject, stage chip, since when; a click changes the stage.
/// Used on the profile and in the Inbox's person pane.
class JourneysList extends StatefulWidget {
  const JourneysList({required this.contactId, required this.canEdit, super.key});

  final String contactId;
  final bool canEdit;

  @override
  State<JourneysList> createState() => _JourneysListState();
}

class _JourneysListState extends State<JourneysList> {
  @override
  void initState() {
    super.initState();
    context.read<JourneysCubit>().watch(widget.contactId);
  }

  @override
  void didUpdateWidget(JourneysList old) {
    super.didUpdateWidget(old);
    if (old.contactId != widget.contactId) {
      context.read<JourneysCubit>().watch(widget.contactId);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = Localizations.localeOf(context).languageCode;
    final JourneysCubit cubit = context.read<JourneysCubit>();
    return BlocBuilder<JourneysCubit, JourneysState>(
      builder: (BuildContext context, JourneysState s) {
        if (!s.loaded) {
          return const AppSkeleton(rows: 2);
        }
        if (s.journeys.isEmpty) {
          return Text(
            s.failure == null ? InboxStrings.journeyEmpty.tr() : s.failure!.messageKey.tr(),
            style: t.caption.copyWith(color: c.textMuted),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            for (final JourneyEntity j in s.journeys)
              _JourneyRow(
                key: ValueKey<String>('journey_${j.id}'),
                journey: j,
                lang: lang,
                onPressed: widget.canEdit
                    ? () => unawaited(showJourneyStageDialog(context, cubit: cubit, journey: j))
                    : null,
              ),
          ],
        );
      },
    );
  }
}

/// The label of a lost journey's reason (specs/019 FR-023).
String lostReasonLabel(JourneyLostReason r) => switch (r) {
  JourneyLostReason.price => GrowthStrings.lostPrice,
  JourneyLostReason.otherClinic => GrowthStrings.lostOtherClinic,
  JourneyLostReason.farOrTiming => GrowthStrings.lostFarOrTiming,
  JourneyLostReason.fear => GrowthStrings.lostFear,
  JourneyLostReason.later => GrowthStrings.lostLater,
  JourneyLostReason.noAnswer => GrowthStrings.lostNoAnswer,
  JourneyLostReason.wrongNumber => GrowthStrings.lostWrongNumber,
  JourneyLostReason.notInterested => GrowthStrings.lostNotInterested,
  JourneyLostReason.other => GrowthStrings.lostOther,
}.tr();

/// "Lost: Price · the note", or for an older journey with only its text "Lost: Other (written) · the text".
String? lostReasonText(JourneyEntity j) {
  final String note = (j.lostReason ?? '').trim();
  final JourneyLostReason? code = j.lostReasonCode;
  if (code == null && note.isEmpty) {
    return null;
  }
  final String label = code == null ? GrowthStrings.lostOtherWritten.tr() : lostReasonLabel(code);
  return InboxStrings.journeyLostWith.tr(args: <String>[note.isEmpty ? label : '$label · $note']);
}

class _JourneyRow extends StatelessWidget {
  const _JourneyRow({required this.journey, required this.lang, this.onPressed, super.key});

  final JourneyEntity journey;
  final String lang;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final JourneyEntity j = journey;
    final String subject = j.subjectIn(lang) ?? InboxStrings.journeyFirstEnquiry.tr();
    final String when = AppFormat.date(j.stageAt.toLocal(), lang);
    final String? reason = j.stage == JourneyStage.lost ? lostReasonText(j) : null;
    return AppListTile(
      title: subject,
      subtitle: Text(
        reason ?? when,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: t.caption.copyWith(color: c.textMuted),
      ),
      trailing: AppStatusChip(label: journeyStageLabel(j.stage), tone: _tone(j.stage)),
      onPressed: onPressed,
    );
  }
}

class _NewJourneyDialog extends StatefulWidget {
  const _NewJourneyDialog({required this.cubit, required this.contactId, required this.subjects});

  final JourneysCubit cubit;
  final String contactId;
  final JourneySubjects subjects;

  @override
  State<_NewJourneyDialog> createState() => _NewJourneyDialogState();
}

class _NewJourneyDialogState extends State<_NewJourneyDialog> {
  late JourneySubjectKind _kind = widget.subjects.departments.isNotEmpty
      ? JourneySubjectKind.department
      : (widget.subjects.items.isNotEmpty ? JourneySubjectKind.item : JourneySubjectKind.free);
  FilterOption? _picked;
  final TextEditingController _text = TextEditingController();
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final Failure? f = await widget.cubit.open(
      OpenJourneyParams(
        contactId: widget.contactId,
        subjectKind: _kind,
        subjectId: _picked?.id,
        subjectText: _text.text,
      ),
    );
    if (!mounted) {
      return;
    }
    if (f is ValidationFailure) {
      setState(() {
        _saving = false;
        _error = f.messageKey.tr();
      });
      return;
    }
    Navigator.of(context).pop(f ?? true);
  }

  @override
  Widget build(BuildContext context) {
    final String lang = Localizations.localeOf(context).languageCode;
    final List<FilterOption> options = _kind == JourneySubjectKind.department
        ? widget.subjects.departments
        : widget.subjects.items;
    return AppDialog(
      title: InboxStrings.journeyNewTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppSegmented<JourneySubjectKind>(
            label: InboxStrings.journeySubject.tr(),
            segments: <AppSegment<JourneySubjectKind>>[
              if (widget.subjects.departments.isNotEmpty)
                AppSegment<JourneySubjectKind>(
                  value: JourneySubjectKind.department,
                  label: InboxStrings.journeyKindDepartment.tr(),
                ),
              if (widget.subjects.items.isNotEmpty)
                AppSegment<JourneySubjectKind>(
                  value: JourneySubjectKind.item,
                  label: InboxStrings.journeyKindItem.tr(),
                ),
              AppSegment<JourneySubjectKind>(
                value: JourneySubjectKind.free,
                label: InboxStrings.journeyKindFree.tr(),
              ),
            ],
            value: _kind,
            onChanged: (JourneySubjectKind k) => setState(() {
              _kind = k;
              _picked = null;
              _error = null;
            }),
          ),
          if (_kind == JourneySubjectKind.free)
            AppTextField(
              key: const ValueKey<String>('journey_text'),
              controller: _text,
              autofocus: true,
              label: InboxStrings.journeySubject.tr(),
              hint: InboxStrings.journeySubjectHint.tr(),
              help: InboxStrings.journeySubjectHelp.tr(),
              maxLength: JourneyRules.subjectMax,
              errorText: _error,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => unawaited(_save()),
            )
          else ...<Widget>[
            AppSelect<FilterOption>(
              key: const ValueKey<String>('journey_pick'),
              items: options,
              labelOf: (FilterOption o) => o.nameFor(lang),
              value: _picked,
              placeholder: InboxStrings.journeyChoose.tr(),
              onChanged: (FilterOption o) => setState(() {
                _picked = o;
                _error = null;
              }),
            ),
            if (_error != null)
              Text(_error!, style: context.type.caption.copyWith(color: context.colors.danger)),
          ],
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('journey_save'),
          label: CommonStrings.save.tr(),
          isLoading: _saving,
          onPressed: () => unawaited(_save()),
        ),
      ],
    );
  }
}

class _StageDialog extends StatefulWidget {
  const _StageDialog({required this.cubit, required this.journey});

  final JourneysCubit cubit;
  final JourneyEntity journey;

  @override
  State<_StageDialog> createState() => _StageDialogState();
}

class _StageDialogState extends State<_StageDialog> {
  late JourneyStage _stage = widget.journey.stage;
  late final TextEditingController _reason = TextEditingController(
    text: widget.journey.lostReason ?? '',
  );
  late JourneyLostReason? _code = widget.journey.lostReasonCode;
  String? _error;
  bool _saving = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final Failure? f = await widget.cubit.setStage(
      JourneyStageParams(
        journeyId: widget.journey.id,
        stage: _stage,
        lostReason: _reason.text,
        lostReasonCode: _code,
      ),
    );
    if (!mounted) {
      return;
    }
    if (f is ValidationFailure) {
      setState(() {
        _saving = false;
        _error = f.messageKey.tr();
      });
      return;
    }
    Navigator.of(context).pop(f ?? true);
  }

  @override
  Widget build(BuildContext context) {
    final String lang = Localizations.localeOf(context).languageCode;
    return AppDialog(
      title: InboxStrings.journeyChangeStage.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(
            widget.journey.subjectIn(lang) ?? InboxStrings.journeyFirstEnquiry.tr(),
            style: context.type.bodyStrong.copyWith(color: context.colors.textPrimary),
          ),
          AppSelect<JourneyStage>(
            key: const ValueKey<String>('journey_stage'),
            items: JourneyStage.values,
            labelOf: journeyStageLabel,
            value: _stage,
            label: InboxStrings.journeyStage.tr(),
            placeholder: InboxStrings.journeyStage.tr(),
            onChanged: (JourneyStage s) => setState(() {
              _stage = s;
              _error = null;
            }),
          ),
          if (_stage == JourneyStage.lost) ...<Widget>[
            AppSelect<JourneyLostReason>(
              key: const ValueKey<String>('journey_lost_code'),
              items: JourneyLostReason.values,
              labelOf: lostReasonLabel,
              value: _code,
              label: GrowthStrings.lostReasonLabel.tr(),
              help: GrowthStrings.lostReasonHelp.tr(),
              placeholder: GrowthStrings.lostReasonLabel.tr(),
              onChanged: (JourneyLostReason r) => setState(() {
                _code = r;
                _error = null;
              }),
            ),
            AppTextField(
              key: const ValueKey<String>('journey_lost_reason'),
              controller: _reason,
              label: GrowthStrings.lostNoteLabel.tr(),
              hint: InboxStrings.journeyLostReasonHint.tr(),
              help: GrowthStrings.lostNoteHelp.tr(),
              maxLength: JourneyRules.lostReasonMax,
              errorText: _error,
              onChanged: (_) => setState(() => _error = null),
              onSubmitted: (_) => unawaited(_save()),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('journey_stage_save'),
          label: CommonStrings.save.tr(),
          isLoading: _saving,
          disabledReason: _stage == JourneyStage.lost && _code == null
              ? GrowthStrings.lostNeedReason.tr()
              : null,
          onPressed: _stage == JourneyStage.lost && _code == null ? null : () => unawaited(_save()),
        ),
      ],
    );
  }
}

/// The journeys of one person with a small "+ New" (the Inbox's person pane). Gives itself the
/// [JourneysCubit] it needs.
class PersonJourneys extends StatelessWidget {
  const PersonJourneys({
    required this.contactId,
    required this.canEdit,
    required this.create,
    super.key,
  });

  final String contactId;
  final bool canEdit;
  final JourneysCubit Function() create;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocProvider<JourneysCubit>(
      key: ValueKey<String>('journeys_$contactId'),
      create: (_) => create(),
      child: Builder(
        builder: (BuildContext context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    InboxStrings.journeyTitle.tr(),
                    style: context.type.label.copyWith(color: c.textSecondary),
                  ),
                ),
                if (canEdit)
                  AppButton(
                    key: const ValueKey<String>('person_journey_new'),
                    label: InboxStrings.journeyNew.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () => unawaited(
                      showNewJourneyDialog(
                        context,
                        cubit: context.read<JourneysCubit>(),
                        contactId: contactId,
                      ),
                    ),
                  ),
              ],
            ),
            JourneysList(contactId: contactId, canEdit: canEdit),
          ],
        ),
      ),
    );
  }
}
