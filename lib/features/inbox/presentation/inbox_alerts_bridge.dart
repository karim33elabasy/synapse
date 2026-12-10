import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/settings/domain/usecases/messages_settings_usecases.dart';

/// The one place the Inbox raises notices (specs/016 T026): a bell alert and a Windows notice for
/// each new message from a person, told once per message on this PC (`inbox_alert_marks`), several
/// at once collapsed into "5 new messages". Only for a member who sees the Inbox and has "Tell me
/// about new messages" on. A phone push would be one more listener here.
class InboxAlertsBridge {
  InboxAlertsBridge({
    required this.watchUnnoticed,
    required this.markNoticed,
    required this.watchNotices,
    required this.raise,
    required this.clock,
  });

  final WatchUnnoticedMessagesUsecase watchUnnoticed;
  final MarkMessagesNoticedUsecase markNoticed;
  final WatchMessageNoticesUsecase watchNotices;
  final Future<void> Function(AlertEntity alert) raise;
  final ClockService clock;

  /// Only messages this recent are told about; older ones (a first sync, a PC that was off) are
  /// marked silently, so opening the app never floods the bell.
  static const Duration fresh = Duration(minutes: 15);

  StreamSubscription<Either<Failure, bool>>? _switch;
  StreamSubscription<Either<Failure, List<InboundNotice>>>? _messages;
  bool _on = true;
  bool _working = false;

  static bool mayHear(CurrentMember? m) => m != null && m.can(Permission.inboxView);

  /// Call when the unlocked member changes.
  Future<void> setMember(CurrentMember? member) async {
    await _stop();
    if (!mayHear(member)) {
      return;
    }
    _switch = watchNotices(params: member!.memberId).listen((Either<Failure, bool> r) {
      _on = r.getOrElse(() => true);
    });
    _messages = watchUnnoticed(params: const NoParams())
        .listen((Either<Failure, List<InboundNotice>> r) {
          r.fold((_) {}, (List<InboundNotice> list) => unawaited(_handle(list)));
        });
  }

  Future<void> _handle(List<InboundNotice> list) async {
    if (list.isEmpty || _working) {
      return;
    }
    _working = true;
    try {
      final DateTime since = clock.now().toUtc().subtract(fresh);
      final List<InboundNotice> recent = list
          .where((InboundNotice n) => !n.occurredAt.isBefore(since))
          .toList();
      await markNoticed(params: <String>[for (final InboundNotice n in list) n.messageId]);
      if (!_on || recent.isEmpty) {
        return;
      }
      await raise(alertFor(recent, clock.now()));
    } finally {
      _working = false;
    }
  }

  /// One alert for [recent] (newest first): the person and their words, or "N new messages".
  static AlertEntity alertFor(List<InboundNotice> recent, DateTime now) {
    final InboundNotice first = recent.first;
    if (recent.length == 1) {
      final String words = first.text.length > 80 ? '${first.text.substring(0, 80)}…' : first.text;
      return AlertEntity(
        id: 'inbox:${first.messageId}',
        titleKey: InboxStrings.noticeNewMessage,
        titleArgs: <String>[first.from],
        bodyKey: words.isEmpty ? null : InboxStrings.noticeBody,
        bodyArgs: <String>[words],
        createdAt: now,
        route: AppRoutes.inboxOf(first.conversationId),
      );
    }
    final bool one = recent.every((InboundNotice n) => n.conversationId == first.conversationId);
    return AlertEntity(
      id: 'inbox:many:${first.messageId}',
      titleKey: InboxStrings.noticeMany,
      titleArgs: <String>['${recent.length}'],
      bodyKey: InboxStrings.noticeManyBody,
      createdAt: now,
      route: one ? AppRoutes.inboxOf(first.conversationId) : AppRoutes.inbox,
    );
  }

  Future<void> _stop() async {
    await _switch?.cancel();
    await _messages?.cancel();
    _switch = null;
    _messages = null;
    _on = true;
  }

  Future<void> dispose() => _stop();
}
