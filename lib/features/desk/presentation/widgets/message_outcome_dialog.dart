import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/desk_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/desk/domain/duties_repository.dart';

/// The words of an outcome.
String messageOutcomeKey(MessageOutcome o) => switch (o) {
  MessageOutcome.booked => InboxStrings.boardOutcomeBooked,
  MessageOutcome.reached => InboxStrings.boardOutcomeReached,
  MessageOutcome.noAnswer => InboxStrings.boardOutcomeNoAnswer,
  MessageOutcome.notInterested => InboxStrings.boardOutcomeNotInterested,
  MessageOutcome.wrongNumber => InboxStrings.boardOutcomeWrongNumber,
  MessageOutcome.declined => DeskStrings.deskWebRequestDecline,
};

/// "How did the call go?" (specs/016 ui-contract "Outcomes sheet"): one outcome as a chip and an
/// optional note. Returns the choice, or null when cancelled.
Future<({MessageOutcome outcome, String? note})?> showMessageOutcomeDialog(
  BuildContext context, {
  String? who,
}) => showAppDialog<({MessageOutcome outcome, String? note})>(
  context,
  builder: (BuildContext _) => _OutcomeDialog(who: who),
);

class _OutcomeDialog extends StatefulWidget {
  const _OutcomeDialog({this.who});

  final String? who;

  @override
  State<_OutcomeDialog> createState() => _OutcomeDialogState();
}

class _OutcomeDialogState extends State<_OutcomeDialog> {
  final TextEditingController _note = TextEditingController();
  MessageOutcome? _picked;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final MessageOutcome? o = _picked;
    if (o == null) {
      return;
    }
    final String n = _note.text.trim();
    Navigator.of(context).pop((outcome: o, note: n.isEmpty ? null : n));
  }

  @override
  Widget build(BuildContext context) {
    final String? who = widget.who;
    return AppDialog(
      title: InboxStrings.boardOutcomesTitle.tr(),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s12,
        children: <Widget>[
          if (who != null && who.isNotEmpty) Text(who),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (final MessageOutcome o in MessageOutcome.values)
                if (o != MessageOutcome.declined)
                  AppChip(
                    key: ValueKey<String>('outcome_${o.value}'),
                    label: messageOutcomeKey(o).tr(),
                    selected: _picked == o,
                    onPressed: () => setState(() => _picked = o),
                  ),
            ],
          ),
          AppTextField(
            key: const ValueKey<String>('outcome_note'),
            controller: _note,
            label: InboxStrings.boardOutcomeNote.tr(),
            help: DeskStrings.callNoteHelp.tr(),
            maxLength: 500,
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
          key: const ValueKey<String>('outcome_save'),
          label: CommonStrings.save.tr(),
          onPressed: _picked == null ? null : _save,
          disabledReason: InboxStrings.boardOutcomesTitle.tr(),
        ),
      ],
    );
  }
}
