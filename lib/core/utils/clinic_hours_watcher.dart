import 'dart:async';

import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/time_input.dart';

/// Keeps [TimeInput.clinicHours] on the clinic's real hours (the earliest start and the latest end of the
/// doctors' periods), so a time typed as «7» lands where the clinic works (phase 2 time field).
class ClinicHoursWatcher {
  ClinicHoursWatcher({required this.db});

  final AppDatabase db;
  StreamSubscription<List<DbRow>>? _sub;

  void start() {
    _sub ??= db
        .watch('SELECT starts, ends FROM ${Tables.doctorPeriods} WHERE deleted_at IS NULL')
        .listen(apply);
  }

  /// The earliest start and the latest end (an end at or before its start runs past midnight).
  static ({int start, int end})? hoursOf(List<DbRow> rows) {
    int? start;
    int? end;
    int clock(Object? t) {
      final List<String> p = ((t as String?) ?? '00:00').split(':');
      return (int.tryParse(p.first) ?? 0) * 60 + (p.length > 1 ? int.tryParse(p[1]) ?? 0 : 0);
    }

    for (final DbRow r in rows) {
      final int s = clock(r['starts']);
      int e = clock(r['ends']);
      if (e <= s) {
        e += TimeInput.minutesPerDay;
      }
      if (start == null || s < start) {
        start = s;
      }
      if (end == null || e > end) {
        end = e;
      }
    }
    return start == null || end == null ? null : (start: start, end: end);
  }

  void apply(List<DbRow> rows) {
    final ({int start, int end})? h = hoursOf(rows);
    if (h != null) {
      TimeInput.clinicHours = h;
    }
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
