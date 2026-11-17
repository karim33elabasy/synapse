import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_gender.dart';

/// Rules about adding and re-checking alerts.
abstract class AlertRule {
  /// Longest alert text, after trim.
  static const int maxText = 200;

  /// Pregnancy is only for female patients; every other kind is open to all.
  static bool canAdd(AlertKind kind, PatientGender? gender) =>
      kind != AlertKind.pregnancy || gender == PatientGender.female;

  /// A pregnancy whose re-check date has come.
  static bool needsRecheck(PatientAlert alert, DateTime today) => alert.needsRecheck(today);

  /// `recheck_on = recorded_at + months`, clamped to the last day of a short month.
  static DateTime recheckDate(DateTime recordedAt, int months) {
    final int total = recordedAt.year * 12 + (recordedAt.month - 1) + months;
    final int year = total ~/ 12;
    final int month = total % 12 + 1;
    final int lastDay = DateTime.utc(year, month + 1, 0).day;
    return DateTime.utc(year, month, recordedAt.day > lastDay ? lastDay : recordedAt.day);
  }
}

/// What the alert strip shows for one patient.
class AlertStrip extends Equatable {
  const AlertStrip({required this.kinds, required this.lines, required this.hidden});

  /// Kinds present, in strip order, without repeats.
  final List<AlertKind> kinds;

  /// Alert text lines (only with permission to see details).
  final List<String> lines;

  /// How many alerts are not listed in [lines] ("+N more").
  final int hidden;

  /// Kind words only: the viewer may not read alert text.
  bool get kindsOnly => lines.isEmpty;

  bool get isEmpty => kinds.isEmpty;

  static const List<AlertKind> order = <AlertKind>[
    AlertKind.allergy,
    AlertKind.medication,
    AlertKind.chronic,
    AlertKind.pregnancy,
    AlertKind.other,
  ];

  static int _rank(AlertKind k) => order.indexOf(k);

  /// With [alerts] and [canSeeDetails]: ordered text lines, [maxLines] shown and the rest counted.
  /// Without details (or when only [alertKinds] is known): kind words only.
  /// Never empty when [alertKinds] is not empty.
  static AlertStrip of({
    List<PatientAlert> alerts = const <PatientAlert>[],
    List<AlertKind> alertKinds = const <AlertKind>[],
    required bool canSeeDetails,
    int maxLines = 2,
  }) {
    if (canSeeDetails && alerts.isNotEmpty) {
      final List<PatientAlert> sorted = <PatientAlert>[...alerts]
        ..sort((PatientAlert a, PatientAlert b) => _rank(a.kind).compareTo(_rank(b.kind)));
      final List<AlertKind> kinds = _distinct(sorted.map((PatientAlert a) => a.kind));
      final int shown = sorted.length < maxLines ? sorted.length : maxLines;
      return AlertStrip(
        kinds: kinds,
        lines: <String>[for (final PatientAlert a in sorted.take(shown)) a.text],
        hidden: sorted.length - shown,
      );
    }
    final List<AlertKind> source = alertKinds.isNotEmpty
        ? alertKinds
        : alerts.map((PatientAlert a) => a.kind).toList();
    final List<AlertKind> kinds = _distinct(<AlertKind>[...source]..sort(_byRank));
    return AlertStrip(kinds: kinds, lines: const <String>[], hidden: 0);
  }

  static int _byRank(AlertKind a, AlertKind b) => _rank(a).compareTo(_rank(b));

  static List<AlertKind> _distinct(Iterable<AlertKind> kinds) {
    final List<AlertKind> out = <AlertKind>[];
    for (final AlertKind k in kinds) {
      if (!out.contains(k)) {
        out.add(k);
      }
    }
    return out;
  }

  @override
  List<Object?> get props => <Object?>[kinds, lines, hidden];
}
