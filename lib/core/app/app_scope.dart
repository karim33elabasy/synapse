import 'package:flutter/widgets.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/utils/app_logger.dart';
import 'package:synapse/core/utils/member_language.dart';
import 'package:synapse/core/utils/services_locator.dart';

/// The root of the running app. It can restart the app in place on another database file: the
/// practice copy (specs/012 R12) and back to the real one, without closing the window.
///
/// A restart closes the database (sync stops with it), clears every registration, sets
/// everything up again on the chosen file, and rebuilds the widget tree under a new key, so no
/// screen keeps a stream of the old file.
class AppScope extends StatefulWidget {
  const AppScope({required this.child, super.key});

  final Widget child;

  static _AppScopeState? _state;

  /// Restarts on the practice copy ([practice] true) or on the real database. Returns false when
  /// no scope is mounted (tests, the startup error screens).
  static Future<bool> relaunch({required bool practice}) async {
    final _AppScopeState? s = _state;
    if (s == null || !s.mounted) {
      return false;
    }
    await s._relaunch(practice);
    return true;
  }

  @override
  State<AppScope> createState() => _AppScopeState();
}

class _AppScopeState extends State<AppScope> {
  Key _key = UniqueKey();
  bool _busy = false;

  /// While the database is swapped nothing under the scope is built (it would read the old one).
  bool _swapping = false;

  @override
  void initState() {
    super.initState();
    AppScope._state = this;
  }

  @override
  void dispose() {
    if (AppScope._state == this) {
      AppScope._state = null;
    }
    super.dispose();
  }

  Future<void> _relaunch(bool practice) async {
    if (_busy) {
      return;
    }
    _busy = true;
    try {
      // Nothing may keep reading the old file while it is swapped.
      setState(() => _swapping = true);
      await WidgetsBinding.instance.endOfFrame;
      if (getIt.isRegistered<AppDatabase>()) {
        await getIt<AppDatabase>().close();
      }
      await getIt.reset();
      if (practice) {
        await PracticeSandbox.createCopy();
      } else {
        await PracticeSandbox.discard();
      }
      PracticeSandbox.active.value = practice;
      await setupLocator(
        databaseFile: practice ? PracticeSandbox.fileName : DatabaseOpener.fileName,
        connectSync: !practice,
      );
      await getIt<MemberLanguage>().restoreLastGender();
    } on Object catch (e) {
      AppLogger.error('relaunch failed: ${e.runtimeType}');
      // Back to the real data whatever happened: practice must never trap the clinic.
      if (practice) {
        PracticeSandbox.active.value = false;
        if (getIt.isRegistered<AppDatabase>()) {
          await getIt<AppDatabase>().close();
        }
        await getIt.reset();
        await PracticeSandbox.discard();
        await setupLocator();
      } else {
        rethrow;
      }
    } finally {
      _busy = false;
      if (mounted) {
        setState(() {
          _swapping = false;
          _key = UniqueKey();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => _swapping
      ? const ColoredBox(color: Color(0xFFF7F8FA), child: SizedBox.expand())
      : KeyedSubtree(key: _key, child: widget.child);
}
