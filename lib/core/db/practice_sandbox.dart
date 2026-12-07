import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:synapse/core/db/database_opener.dart';

/// The practice run's copy of this PC's database (specs/012 R12).
///
/// Practice works on the real screens, but on a copy of the database file that is opened with
/// the same key and never synced. Nothing done in practice can reach the real data, the server,
/// another PC, the money totals or the numbering. "Stop practice" or "Start for real" throws the
/// copy away; a PC that closes during practice drops it at the next start.
abstract class PracticeSandbox {
  static const String fileName = 'practice.db';

  /// A marker kept while practice is open, so a crash still drops the copy at the next start.
  static const String markerName = 'practice.open';

  /// True while the app runs on the practice copy. Process memory only, never saved.
  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);

  static const List<String> _suffixes = <String>['', '-wal', '-shm', '-journal'];

  static Future<String> _dir() async => (await getApplicationSupportDirectory()).path;

  /// Copies the real database (closed by the caller) to the practice file and marks practice as
  /// open. The copy keeps the real file's encryption, so the same key opens it.
  static Future<void> createCopy() async {
    final String dir = await _dir();
    await _deleteCopy(dir);
    for (final String s in _suffixes) {
      final File from = File(p.join(dir, '${DatabaseOpener.fileName}$s'));
      if (from.existsSync()) {
        await from.copy(p.join(dir, '$fileName$s'));
      }
    }
    await File(p.join(dir, markerName)).writeAsString(DateTime.now().toUtc().toIso8601String());
  }

  /// Deletes the practice copy and its marker (called with the copy closed).
  static Future<void> discard() async => _deleteCopy(await _dir());

  /// At start: a copy left by a closed or crashed practice is deleted before anything opens.
  static Future<void> cleanupOnStart() async {
    if (kIsWeb) {
      return; // no practice copy on the web build
    }
    final String dir = await _dir();
    if (File(p.join(dir, markerName)).existsSync() || File(p.join(dir, fileName)).existsSync()) {
      await _deleteCopy(dir);
    }
  }

  static Future<void> _deleteCopy(String dir) async {
    for (final String s in _suffixes) {
      final File f = File(p.join(dir, '$fileName$s'));
      if (f.existsSync()) {
        await f.delete();
      }
    }
    final File marker = File(p.join(dir, markerName));
    if (marker.existsSync()) {
      await marker.delete();
    }
  }
}
