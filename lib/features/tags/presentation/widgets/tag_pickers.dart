import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_tag_picker.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/rules/tag_rules.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_labels.dart';

/// A tag chosen for a person, with the days of a temporary tag.
class PickedTag {
  const PickedTag({required this.option, this.days});

  final AppTagOption option;
  final int? days;
}

/// Opens `AppTagPicker` in a dialog; returns the tag chosen, or null.
Future<AppTagOption?> showTagPickerDialog(
  BuildContext context, {
  required List<AppTagOption> options,
  String? title,
}) {
  return showAppDialog<AppTagOption>(
    context,
    builder: (BuildContext d) => AppDialog(
      title: title ?? TagStrings.pickerTitle.tr(),
      body: AppTagPicker(options: options, onPick: (AppTagOption o) => Navigator.of(d).pop(o)),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(d).pop(),
        ),
      ],
    ),
  );
}

/// "For how many days?" for a temporary tag (ui-contract: the picker asks for the days). Returns
/// the days, or null when cancelled.
Future<int?> askTagDays(BuildContext context, {required int defaultDays}) {
  return showAppDialog<int>(context, builder: (_) => _DaysDialog(defaultDays: defaultDays));
}

/// The picker for a person's tags (Ctrl+T or "+ Tag"): the tags a member may put on, without the
/// ones the person has; a temporary tag then asks for its days.
Future<PickedTag?> pickPersonTag(
  BuildContext context, {
  required List<TagEntity> catalogue,
  required Set<String> has,
}) async {
  final String lang = Localizations.localeOf(context).languageCode;
  final AppTagOption? picked = await showTagPickerDialog(
    context,
    options: TagLabels.options(catalogue, lang, except: has),
  );
  if (picked == null || picked.automatic || !context.mounted) {
    return null;
  }
  final int? defaultDays = picked.temporaryDays;
  if (defaultDays == null) {
    return PickedTag(option: picked);
  }
  final int? days = await askTagDays(context, defaultDays: defaultDays);
  return days == null ? null : PickedTag(option: picked, days: days);
}

class _DaysDialog extends StatefulWidget {
  const _DaysDialog({required this.defaultDays});

  final int defaultDays;

  @override
  State<_DaysDialog> createState() => _DaysDialogState();
}

class _DaysDialogState extends State<_DaysDialog> {
  late final TextEditingController _days = TextEditingController(text: '${widget.defaultDays}');
  String? _error;

  @override
  void dispose() {
    _days.dispose();
    super.dispose();
  }

  void _done() {
    final int? d = int.tryParse(_days.text.trim());
    if (d == null || d < 1 || d > TagRules.daysMax) {
      setState(() => _error = TagStrings.formDaysInvalid.tr(args: <String>['${TagRules.daysMax}']));
      return;
    }
    Navigator.of(context).pop(d);
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: TagStrings.pickerDaysTitle.tr(),
      body: AppTextField(
        key: const ValueKey<String>('tag_days'),
        controller: _days,
        label: TagStrings.formDays.tr(),
        description: TagStrings.formDaysDesc.tr(),
        help: TagStrings.daysHelp.tr(),
        kind: AppTextFieldKind.number,
        maxLength: 4,
        autofocus: true,
        errorText: _error,
        onSubmitted: (_) => _done(),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('tag_days_add'),
          label: TagStrings.pickerAdd.tr(),
          onPressed: _done,
        ),
      ],
    );
  }
}
