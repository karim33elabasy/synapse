import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/widgets/app_tag_picker.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';

/// How tags are worded on screen.
abstract final class TagLabels {
  /// The tag's name in [lang]; a computed tag's name comes from the app's words.
  static String name(TagEntity t, String lang) {
    final String? key = t.isComputed ? ComputedTags.nameKey(t.ruleKey ?? '') : null;
    if (key != null) {
      return key.tr();
    }
    return t.nameIn(lang);
  }

  static String _other(String lang) => lang == 'ar' ? 'en' : 'ar';

  /// The kind chip of the catalogue.
  static String kind(TagEntity t) => switch (t.kind) {
    TagKind.normal => TagStrings.kindNormal.tr(),
    TagKind.temporary => TagStrings.kindTemporaryDays.counted(t.temporaryDays ?? 0),
    TagKind.stage => TagStrings.kindStage.tr(),
    TagKind.system => TagStrings.kindSystem.tr(),
    TagKind.computed => TagStrings.kindComputed.tr(),
  };

  /// "What adds it" of an automatic tag; null for a tag members put on by hand.
  static String? why(TagEntity t, String lang) {
    if (t.isComputed) {
      final String? key = ComputedTags.whyKey(t.ruleKey ?? '');
      return key?.tr() ?? t.descriptionIn(lang);
    }
    if (t.isAutomatic) {
      return t.descriptionIn(lang) ?? TagStrings.catalogueReadOnly.tr();
    }
    return null;
  }

  /// [t] as a picker row. In a filter ([forFilter]) every tag can be chosen, automatic ones too;
  /// on a person only the tags a member may put on.
  static AppTagOption option(TagEntity t, String lang, {bool forFilter = false}) {
    final AppTagGroup group = t.isAutomatic
        ? AppTagGroup.system
        : (t.recent && !forFilter
              ? AppTagGroup.recent
              : (t.ownerSynapse ? AppTagGroup.synapse : AppTagGroup.clinic));
    final String label = name(t, lang);
    final String other = t.isComputed ? label : t.nameIn(_other(lang));
    return AppTagOption(
      id: t.id,
      label: label,
      otherLabel: other == label ? null : other,
      group: group,
      specialty: t.isAutomatic ? null : t.specialtyIn(lang),
      colorIndex: t.isAutomatic ? null : t.colorIndex,
      peopleCount: t.isComputed ? null : t.peopleCount,
      temporaryDays: forFilter ? null : t.temporaryDays,
      automatic: !forFilter && !t.isPickable,
    );
  }

  /// Picker rows for [tags], leaving out [except] (tags already on the person or in the filter).
  /// On a person, archived and computed tags are left out; system tags show muted.
  static List<AppTagOption> options(
    List<TagEntity> tags,
    String lang, {
    bool forFilter = false,
    Set<String> except = const <String>{},
  }) => <AppTagOption>[
    for (final TagEntity t in tags)
      if (!except.contains(t.id) && (forFilter || (!t.isArchived && !t.isComputed)))
        option(t, lang, forFilter: forFilter),
  ];
}
