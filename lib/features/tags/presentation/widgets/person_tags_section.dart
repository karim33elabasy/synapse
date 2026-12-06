import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/presentation/manager/person_tags_cubit.dart';
import 'package:synapse/features/tags/presentation/widgets/person_tag_chips.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_labels.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_pickers.dart';

/// Opens the picker for the person of [cubit] and adds the chosen tag (Ctrl+T or "+ Tag").
Future<void> addPersonTag(BuildContext context, PersonTagsCubit cubit) async {
  final PickedTag? picked = await pickPersonTag(
    context,
    catalogue: cubit.state.catalogue,
    has: cubit.state.ids,
  );
  if (picked == null || !context.mounted) {
    return;
  }
  // An exclusive group (review A item 14): the person's other tag of that group comes off; say which.
  final String lang = context.locale.languageCode;
  String? group;
  for (final TagEntity t in cubit.state.catalogue) {
    if (t.id == picked.option.id) {
      group = t.exclusiveGroup;
    }
  }
  final List<PersonTagEntity> replaced = group == null
      ? const <PersonTagEntity>[]
      : cubit.state.tags
            .where(
              (PersonTagEntity p) => p.tag.exclusiveGroup == group && p.tagId != picked.option.id,
            )
            .toList();
  final Failure? f = await cubit.add(picked.option.id, days: picked.days);
  if (context.mounted && f == null && replaced.isNotEmpty) {
    final PersonTagEntity old = replaced.first;
    AppToast.show(
      context,
      message: TagStrings.groupReplaced.tr(
        args: <String>[TagLabels.name(old.tag, lang), picked.option.label],
      ),
      actionLabel: TagStrings.pickerUndo.tr(),
      onAction: () => cubit.add(old.tagId),
    );
    return;
  }
  if (context.mounted) {
    AppToast.show(
      context,
      message: f == null
          ? TagStrings.pickerAdded.tr(args: <String>[picked.option.label])
          : f.messageKey.tr(),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
  }
}

/// Takes [tag] off the person, with "Undo" on the notice.
Future<void> removePersonTag(
  BuildContext context,
  PersonTagsCubit cubit,
  PersonTagEntity tag,
) async {
  final String label = TagLabels.name(tag.tag, context.locale.languageCode);
  final Failure? f = await cubit.remove(tag.tagId);
  if (!context.mounted) {
    return;
  }
  if (f != null) {
    AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
    return;
  }
  final DateTime? ends = tag.expiresAt;
  final int? daysLeft = ends == null
      ? null
      : ends.difference(DateTime.now().toUtc()).inHours ~/ 24 + 1;
  AppToast.show(
    context,
    message: TagStrings.pickerRemoved.tr(args: <String>[label]),
    actionLabel: TagStrings.pickerUndo.tr(),
    onAction: () => cubit.add(tag.tagId, days: daysLeft),
  );
}

/// A person's tags on the profile (they replace the old flags: same place, same look), with
/// "+ Tag" for a member who may tag people. Shows nothing until loaded, or when there is nothing
/// to show and nothing to add.
class PersonTagsSection extends StatelessWidget {
  const PersonTagsSection({
    required this.canEdit,
    this.hiddenRuleKeys = const <String>{},
    super.key,
  });

  final bool canEdit;

  /// Computed tags left out here (the profile header already says them).
  final Set<String> hiddenRuleKeys;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PersonTagsCubit, PersonTagsState>(
      builder: (BuildContext context, PersonTagsState s) {
        if (!s.loaded) {
          return const SizedBox.shrink();
        }
        final List<PersonTagEntity> shown = <PersonTagEntity>[
          for (final PersonTagEntity t in s.tags)
            if (!hiddenRuleKeys.contains(t.tag.ruleKey)) t,
        ];
        if (shown.isEmpty && !canEdit) {
          return const SizedBox.shrink();
        }
        final PersonTagsCubit cubit = context.read<PersonTagsCubit>();
        return PersonTagChips(
          tags: shown,
          addKey: const ValueKey<String>('profile_add_tag'),
          onAdd: canEdit ? () => addPersonTag(context, cubit) : null,
          onRemove: canEdit ? (PersonTagEntity t) => removePersonTag(context, cubit, t) : null,
        );
      },
    );
  }
}
