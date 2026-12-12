import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';

/// How many booking conflicts are open in this branch, kept live for the rail badge.
class OpenConflictsCount extends ValueNotifier<int> {
  OpenConflictsCount(AppDatabase db, String branchId) : super(0) {
    _sub = db
        .watch(
          "SELECT COUNT(*) AS n FROM ${Tables.bookingConflicts} "
          "WHERE branch_id = ? AND status = 'open' AND deleted_at IS NULL",
          parameters: <Object?>[branchId],
        )
        .listen((List<DbRow> rows) {
          final Object? n = rows.isEmpty ? 0 : rows.first['n'];
          value = n is int ? n : 0;
        });
  }

  late final StreamSubscription<List<DbRow>> _sub;

  @override
  void dispose() {
    unawaited(_sub.cancel());
    super.dispose();
  }
}
