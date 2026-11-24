import 'package:equatable/equatable.dart';

/// One line of the report "Services and diagnoses with no next step" (specs/017 FR-037, research R19): a service
/// or diagnosis recorded in the period, how many times, whether a switched-on rule follows it, and how many of the
/// patients who had it have no later booking and are in no flow.
class NextStepRow extends Equatable {
  const NextStepRow({
    required this.itemId,
    required this.isDiagnosis,
    required this.recorded,
    required this.patients,
    required this.noNextStep,
    required this.hasRule,
    this.names = const <String, String>{},
    this.departmentNames = const <String, String>{},
  });

  final String itemId;
  final bool isDiagnosis;

  /// Times recorded in the period (one per visit item).
  final int recorded;

  /// Patients who had it in the period.
  final int patients;

  /// Of [patients]: no booking after their latest visit with it and not inside any flow.
  final int noNextStep;

  /// A switched-on rule names this item on its service or diagnosis event.
  final bool hasRule;

  /// The item's names by language, with `''` for the catalogue's own name; empty when it left the catalogue.
  final Map<String, String> names;
  final Map<String, String> departmentNames;

  /// The event a rule on this item listens to.
  String get eventKey => isDiagnosis ? 'diagnosis_recorded' : 'service_recorded';

  static String? _in(Map<String, String> m, String lang) {
    final String? v = m[lang] ?? m[''];
    return v == null || v.trim().isEmpty ? null : v.trim();
  }

  String? nameIn(String lang) => _in(names, lang);

  String? departmentIn(String lang) => _in(departmentNames, lang);

  @override
  List<Object?> get props => <Object?>[
    itemId,
    isDiagnosis,
    recorded,
    patients,
    noNextStep,
    hasRule,
    names,
    departmentNames,
  ];
}

/// The report's periods (ui-contract "Next steps report").
abstract final class NextStepsPeriod {
  static const List<int> days = <int>[30, 90, 180];
  static const int initial = 90;
}

/// The backfill question's periods (decision 10): the count is shown first and the default answer is No.
abstract final class BackfillPeriod {
  static const List<int> days = <int>[30, 60, 90];
  static const int initial = 30;
}

/// "N patients had this in the last D days": the rule (when saved), its event and item, and the period.
class BackfillCountParams {
  const BackfillCountParams({
    required this.eventKey,
    required this.itemId,
    required this.days,
    this.ruleId,
  });

  final String? ruleId;
  final String eventKey;
  final String itemId;
  final int days;
}
