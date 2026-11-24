import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';
import 'package:synapse/features/tags/domain/entities/tag_filter.dart';

/// The ready lists of the patients screen (specs/016 US4 T041): built-in saved views on a
/// computed tag, hottest first.
enum ReadyList {
  hotToday(ComputedTags.tempHot, InboxStrings.temperatureReadyHotToday),
  readsNoReply(ComputedTags.engReadsNoReply, InboxStrings.temperatureReadyReadsNoReply),
  unreachable(ComputedTags.tempUnreachable, InboxStrings.temperatureReadyUnreachable);

  const ReadyList(this.ruleKey, this.nameKey);

  /// The computed tag the list is made of.
  final String ruleKey;

  /// The list's name (translation key).
  final String nameKey;

  PatientFilter get filter =>
      PatientFilter(tags: TagFilter(all: <String>{ComputedTags.idOf(ruleKey)}));

  PatientSort get sort => PatientSort.hottest;

  /// The ready list [filter] and [sort] stand for; null for any other view.
  static ReadyList? of(PatientFilter filter, PatientSort sort) {
    for (final ReadyList r in values) {
      if (r.filter == filter && r.sort == sort) {
        return r;
      }
    }
    return null;
  }
}
