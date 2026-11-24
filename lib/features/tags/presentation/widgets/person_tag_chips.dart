import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/builtin_tags.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_tag_chip.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_labels.dart';

/// A person's tags as chips (clinic's first, then system and computed ones, which cannot be
/// removed and say what adds them), with "+ Tag" at the end when [onAdd] is given.
///
/// "Check phone" keeps the warning look it had as a flag (specs/011 US3).
class PersonTagChips extends StatelessWidget {
  const PersonTagChips({
    required this.tags,
    this.onRemove,
    this.onAdd,
    this.addLabel,
    this.addKey,
    super.key,
  });

  final List<PersonTagEntity> tags;

  /// Null when this member may not take tags off.
  final ValueChanged<PersonTagEntity>? onRemove;
  final VoidCallback? onAdd;
  final String? addLabel;
  final Key? addKey;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return Wrap(
      spacing: AppSizes.s4 + AppSizes.s2,
      runSpacing: AppSizes.s4 + AppSizes.s2,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: <Widget>[
        for (final PersonTagEntity t in tags) _chip(context, t, lang),
        if (onAdd != null)
          AppTagAddChip(
            key: addKey,
            label: addLabel ?? TagStrings.pickerTitle.tr(),
            shortcut: 'Ctrl T',
            onPressed: onAdd,
          ),
      ],
    );
  }

  Widget _chip(BuildContext context, PersonTagEntity t, String lang) {
    final String label = TagLabels.name(t.tag, lang);
    final ValueChanged<PersonTagEntity>? remove = t.isRemovable ? onRemove : null;
    if (t.tag.builtIn == BuiltinTags.checkPhone) {
      return Row(
        key: ValueKey<String>('person_tag_${t.tagId}'),
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          AppStatusChip(label: label, tone: AppTone.warning, icon: AppIcons.phone),
          if (remove != null)
            AppIconButton(
              icon: AppIcons.close,
              tooltip: '${TagStrings.pickerRemove.tr()}: $label',
              onPressed: () => remove(t),
            ),
        ],
      );
    }
    final DateTime? ends = t.expiresAt;
    final Widget chip = AppTagChip(
      key: ValueKey<String>('person_tag_${t.tagId}'),
      label: label,
      colorIndex: t.colorIndex,
      temporary: ends != null,
      ends: ends == null
          ? null
          : TagStrings.pickerEnds.tr(args: <String>[AppFormat.date(ends.toLocal(), lang)]),
      onRemove: remove == null ? null : () => remove(t),
    );
    final String? why = t.tag.isAutomatic ? TagLabels.why(t.tag, lang) : null;
    return why == null ? chip : Tooltip(message: why, child: chip);
  }
}
