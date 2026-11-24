import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/automation_strings.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/automation/domain/entities/rule.dart';
import 'package:synapse/features/automation/domain/usecases/rule_usecases.dart';

/// The bell for the notes of rules and flow steps ("Notify", specs/017 T036): a note the server wrote for this
/// member, or for their role, becomes one bell alert (and a Windows notice) on this PC, opening the person's
/// profile. Only notes of the last [fresh] minutes are told, each once per session, so a first sync never floods
/// the bell.
class EngineNotesAlertsBridge {
  EngineNotesAlertsBridge({
    required this.watchNotes,
    required this.raise,
    required this.clock,
    required this.lang,
  });

  final WatchEngineNotesUsecase watchNotes;
  final Future<void> Function(AlertEntity alert) raise;
  final ClockService clock;

  /// The interface language now (`ar` or `en`), for the note's words.
  final String Function() lang;

  static const Duration fresh = Duration(minutes: 15);

  StreamSubscription<Either<Failure, List<EngineNote>>>? _sub;
  final Set<String> _told = <String>{};

  /// Call when the unlocked member changes; a null member stops listening.
  Future<void> setMember(CurrentMember? member) async {
    await _stop();
    if (member == null) {
      return;
    }
    final DateTime since = clock.now().toUtc().subtract(fresh);
    _sub =
        watchNotes(
          params: EngineNotesParams(memberId: member.memberId, since: since),
        ).listen((Either<Failure, List<EngineNote>> r) {
          r.fold((_) {}, _handle);
        });
  }

  void _handle(List<EngineNote> notes) {
    final DateTime cut = clock.now().toUtc().subtract(fresh);
    for (final EngineNote n in notes.reversed) {
      if (n.at.isBefore(cut) || !_told.add(n.id)) {
        continue;
      }
      unawaited(raise(alertFor(n, clock.now(), lang())));
    }
  }

  static AlertEntity alertFor(EngineNote n, DateTime now, String lang) {
    final String? text = n.textIn(lang);
    return AlertEntity(
      id: 'engine_note:${n.id}',
      titleKey: AutomationStrings.ruleNoteTitle,
      titleArgs: <String>[n.fromIn(lang)],
      bodyKey: text == null ? null : AutomationStrings.ruleNoteBody,
      bodyArgs: <String>[?text],
      createdAt: now,
      route: n.contactId == null ? null : AppRoutes.patient(n.contactId!),
    );
  }

  Future<void> _stop() async {
    await _sub?.cancel();
    _sub = null;
    _told.clear();
  }

  Future<void> dispose() => _stop();
}
