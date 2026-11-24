import 'package:equatable/equatable.dart';

/// The groups the pickers show events, conditions, steps and actions under (ui-contract.md "Rules").
enum CatalogueGroup {
  messages,
  leadsPatients,
  appointments,
  treatment,
  money,
  time,
  tasks,
  flows,
  byHand,
}

/// What a catalogue entry asks for besides its key.
enum CatalogueParam {
  item,
  tag,
  tags,
  flow,
  template,
  role,
  member,
  number,
  days,
  minutes,
  timeOfDay,
  event,
  choice,
  stage,
  text,
  percent,
  list,
}

/// One event, condition, step kind, action or variable, with the translation keys of its name, its description,
/// an example and "when to use it" (FR-039). The keys are constants of AutomationHelpStrings.
class CatalogueEntry extends Equatable {
  const CatalogueEntry({
    required this.key,
    required this.group,
    required this.name,
    required this.description,
    required this.example,
    this.when,
    this.params = const <CatalogueParam>[],
  });

  /// The code stored in the database (`rules.event_key`, a condition's `field`, `flow_steps.kind`, ...).
  final String key;
  final CatalogueGroup group;
  final String name;
  final String description;
  final String example;

  /// "When to use it"; variables have none.
  final String? when;
  final List<CatalogueParam> params;

  @override
  List<Object?> get props => <Object?>[key, group, name, description, example, when, params];
}

/// Finds an entry by its stored key.
CatalogueEntry? entryByKey(List<CatalogueEntry> all, String? key) {
  for (final CatalogueEntry e in all) {
    if (e.key == key) {
      return e;
    }
  }
  return null;
}
