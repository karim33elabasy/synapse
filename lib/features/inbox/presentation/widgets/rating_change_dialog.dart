import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_rating.dart';
import 'package:synapse/features/inbox/domain/params/rating_params.dart';
import 'package:synapse/features/inbox/presentation/widgets/rating_labels.dart';

/// The rating's **Change** dialog (specs/017 ui-contract): grade, service, concerns and a note. Answers the hand
/// rating, or null when cancelled.
Future<HandRatingParams?> showRatingChangeDialog(
  BuildContext context, {
  required ConversationRating current,
  required List<RatingServiceOption> services,
}) => showAppDialog<HandRatingParams>(
  context,
  builder: (_) => _RatingChangeDialog(current: current, services: services),
);

class _RatingChangeDialog extends StatefulWidget {
  const _RatingChangeDialog({required this.current, required this.services});

  final ConversationRating current;
  final List<RatingServiceOption> services;

  @override
  State<_RatingChangeDialog> createState() => _RatingChangeDialogState();
}

class _RatingChangeDialogState extends State<_RatingChangeDialog> {
  static const List<String> _grades = <String>['hot', 'warm', 'cold'];

  late String? _grade = _grades.contains(widget.current.grade) ? widget.current.grade : null;
  late String _service =
      widget.current.itemId ?? widget.current.serviceKey ?? RatingServiceKey.unclear;
  late final Set<RatingConcern> _concerns = RatingConcern.of(widget.current.concerns).toSet();
  late final TextEditingController _note = TextEditingController(
    text: widget.current.source == RatingSource.manual ? widget.current.reason ?? '' : '',
  );

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  List<String> get _serviceKeys => <String>[
    for (final RatingServiceOption s in widget.services) s.id,
    RatingServiceKey.generalCheckup,
    RatingServiceKey.unclear,
  ];

  String _serviceWord(String k) => switch (k) {
    RatingServiceKey.generalCheckup => AutomationStrings.ratingGeneralCheckup.tr(),
    RatingServiceKey.unclear => AutomationStrings.ratingUnclear.tr(),
    _ =>
      widget.services
              .where((RatingServiceOption s) => s.id == k)
              .map((RatingServiceOption s) => s.name)
              .firstOrNull ??
          AutomationStrings.ratingUnclear.tr(),
  };

  void _save() {
    final String? g = _grade;
    if (g == null) {
      return;
    }
    final bool fixed =
        _service == RatingServiceKey.generalCheckup || _service == RatingServiceKey.unclear;
    Navigator.of(context).pop(
      HandRatingParams(
        conversationId: widget.current.conversationId,
        grade: g,
        itemId: fixed ? null : _service,
        serviceKey: fixed ? _service : RatingServiceKey.item,
        concerns: RatingConcern.maskOf(_concerns),
        note: _note.text.trim().isEmpty ? null : _note.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<String> keys = _serviceKeys;
    return AppDialog(
      title: AutomationStrings.ratingChangeTitle.tr(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(AutomationStrings.ratingChangeIntro.tr()),
          AppSelect<String>(
            key: const ValueKey<String>('rating_grade'),
            items: _grades,
            labelOf: (String g) => RatingLabels.grade(g)!.word,
            value: _grade,
            label: AutomationStrings.ratingGrade.tr(),
            help: AutomationStrings.ratingGradeHelp.tr(),
            placeholder: AutomationStrings.ratingChooseGrade.tr(),
            onChanged: (String g) => setState(() => _grade = g),
          ),
          AppSelect<String>(
            key: const ValueKey<String>('rating_service'),
            items: keys,
            labelOf: _serviceWord,
            value: keys.contains(_service) ? _service : RatingServiceKey.unclear,
            label: AutomationStrings.ratingService.tr(),
            help: AutomationStrings.ratingServiceHelp.tr(),
            placeholder: AutomationStrings.ratingUnclear.tr(),
            onChanged: (String k) => setState(() => _service = k),
          ),
          AppDescription(AutomationStrings.ratingConcerns.tr()),
          for (final RatingConcern c in RatingConcern.values)
            AppCheckbox(
              key: ValueKey<String>('rating_concern_${c.name}'),
              value: _concerns.contains(c),
              label: RatingLabels.concern(c),
              help: AutomationStrings.ratingConcernsHelp.tr(),
              onChanged: (bool on) => setState(() => on ? _concerns.add(c) : _concerns.remove(c)),
            ),
          AppTextField(
            key: const ValueKey<String>('rating_note'),
            controller: _note,
            label: AutomationStrings.ratingNote.tr(),
            help: AutomationStrings.ratingNoteHelp.tr(),
            maxLength: HandRatingParams.noteMax,
            minLines: 1,
            maxLines: 3,
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('rating_save'),
          label: CommonStrings.save.tr(),
          onPressed: _grade == null ? null : _save,
          disabledReason: AutomationStrings.ratingChooseGrade.tr(),
        ),
      ],
    );
  }
}
