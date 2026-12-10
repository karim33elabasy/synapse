import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/widgets/app_conversation_tile.dart';
import 'package:synapse/core/widgets/app_message_bubble.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/failures/inbox_failures.dart';

/// The Inbox's words and the shared components' kinds for the domain's codes.
abstract final class InboxLabels {
  static AppTemperature? temperature(InboxTemperature? t) => switch (t) {
    null => null,
    InboxTemperature.hot => AppTemperature.hot,
    InboxTemperature.warm => AppTemperature.warm,
    InboxTemperature.cold => AppTemperature.cold,
    InboxTemperature.notInterested => AppTemperature.notInterested,
    InboxTemperature.unreachable => AppTemperature.unreachable,
    InboxTemperature.notYet => AppTemperature.notYet,
  };

  /// The temperature's reason in one line ("Reads our messages but does not answer").
  static String? temperatureReason(InboxTemperature? t, Engagement e) => switch (t) {
    null => null,
    InboxTemperature.notYet => InboxStrings.temperatureReasonSingle.tr(),
    InboxTemperature.notInterested => InboxStrings.temperatureReasonSaidNo.tr(),
    InboxTemperature.unreachable => InboxStrings.temperatureReasonNoWhatsapp.tr(),
    _ => engagementHint(e),
  };

  /// The header's two-part reason line (specs/017 R30): the intent and what the person does, e.g. "AI 78: asked
  /// about implants and price · Replied within 10 minutes". Only what the person does when not rated.
  static String? reasonLine(ConversationEntity cv) {
    final String? doing = temperatureReason(cv.temperature, cv.engagement);
    final String? intent = cv.aiScore != null
        ? InboxStrings.temperatureReasonAi.tr(
            args: <String>['${cv.aiScore}', (cv.aiReason ?? '').trim()],
          )
        : cv.ratingSource == 'manual'
        ? InboxStrings.temperatureReasonHand.tr()
        : null;
    final List<String> parts = <String>[?intent, ?doing];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  static AppMediaKind? media(MessageKind? k) => switch (k) {
    null || MessageKind.text || MessageKind.template || MessageKind.interactive => null,
    MessageKind.image => AppMediaKind.photo,
    MessageKind.audio => AppMediaKind.voice,
    MessageKind.video => AppMediaKind.video,
    MessageKind.document => AppMediaKind.document,
    MessageKind.button || MessageKind.other => AppMediaKind.other,
  };

  /// Our message's state for the bubble; null for theirs and for one sent by hand.
  static AppMessageStatus? status(MessageEntity m) {
    if (!m.ours || m.byHand && m.state != MessageState.failed) {
      return null;
    }
    return switch (m.state) {
      MessageState.queued || MessageState.manualPending => AppMessageStatus.queued,
      MessageState.sent || MessageState.manualSent => AppMessageStatus.sent,
      MessageState.delivered => AppMessageStatus.delivered,
      MessageState.read => AppMessageStatus.read,
      MessageState.failed => AppMessageStatus.failed,
      MessageState.received => null,
    };
  }

  /// The plain reason a message was not sent.
  static String? failedReason(MessageEntity m) {
    if (m.state != MessageState.failed) {
      return null;
    }
    return InboxSendFailure.keyOf(m.failureCode ?? '').tr();
  }

  /// Whether **Send again** is offered: our own failed message, whose reason can pass, while the
  /// reply window is open (after it closes the same message can only be refused).
  static bool canSendAgain(MessageEntity m, {required bool windowOpen}) =>
      m.ours &&
      !m.byHand &&
      m.state == MessageState.failed &&
      windowOpen &&
      !InboxSendFailure.needsTemplate(m.failureCode) &&
      InboxSendFailure.retryable(m.failureCode);

  /// Whether the failed bubble offers **Send a template** instead: the message needed a template, or
  /// the window has closed since.
  static bool offersTemplate(MessageEntity m, {required bool windowOpen}) =>
      m.ours &&
      !m.byHand &&
      m.state == MessageState.failed &&
      (!windowOpen || InboxSendFailure.needsTemplate(m.failureCode));

  static String waState(WaState s) => switch (s) {
    WaState.confirmed => InboxStrings.whatsappConfirmed.tr(),
    WaState.none => InboxStrings.whatsappNone.tr(),
    WaState.unknown => InboxStrings.whatsappUnknown.tr(),
  };

  static String engagement(Engagement e) => switch (e) {
    Engagement.engaged => InboxStrings.engagementEngaged.tr(),
    Engagement.readsNoReply => InboxStrings.engagementReadsNoReply.tr(),
    Engagement.doesNotRead => InboxStrings.engagementDoesNotRead.tr(),
    Engagement.unreachable => InboxStrings.engagementUnreachable.tr(),
    Engagement.saidNo => InboxStrings.engagementSaidNo.tr(),
    Engagement.unknown => InboxStrings.engagementUnknown.tr(),
  };

  static String engagementHint(Engagement e) => switch (e) {
    Engagement.engaged => InboxStrings.engagementEngagedHint.counted(14),
    Engagement.readsNoReply => InboxStrings.engagementReadsNoReplyHint.counted(3),
    Engagement.doesNotRead => InboxStrings.engagementDoesNotReadHint.counted(3),
    Engagement.unreachable => InboxStrings.engagementUnreachableHint.tr(),
    Engagement.saidNo => InboxStrings.engagementSaidNoHint.tr(),
    Engagement.unknown => InboxStrings.engagementUnknownHint.tr(),
  };

  /// The time of a list row: the time today, "Yesterday", the day name this week, else the date.
  static String listTime(DateTime? utc, DateTime now, String lang) {
    if (utc == null) {
      return '';
    }
    final DateTime t = utc.toLocal();
    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime day = DateTime(t.year, t.month, t.day);
    final int days = today.difference(day).inDays;
    if (days <= 0) {
      return clock(utc);
    }
    if (days == 1) {
      return InboxStrings.threadYesterday.tr();
    }
    if (days < 7) {
      return DateFormat.EEEE(lang == 'ar' ? 'ar' : 'en').format(t);
    }
    return '${t.day.toString().padLeft(2, '0')}/${t.month.toString().padLeft(2, '0')}';
  }

  /// "12:24" on this PC's clock.
  static String clock(DateTime utc) {
    final DateTime t = utc.toLocal();
    return '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  }

  /// A day separator: "Today", "Yesterday", or the weekday and date.
  static String day(DateTime utc, DateTime now, String lang) {
    final DateTime t = utc.toLocal();
    final int days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(t.year, t.month, t.day)).inDays;
    if (days <= 0) {
      return InboxStrings.threadToday.tr();
    }
    if (days == 1) {
      return InboxStrings.threadYesterday.tr();
    }
    final String l = lang == 'ar' ? 'ar' : 'en';
    return '${DateFormat.EEEE(l).format(t)} ${t.day} ${DateFormat.MMM(l).format(t)}';
  }

  /// "Template · Crown reminder" over a template or a conversation message with buttons (specs/017); null otherwise.
  static String? templateLine(MessageEntity m, String lang) {
    final String? name = m.templateNameIn(lang);
    return switch (m.kind) {
      MessageKind.template =>
        name == null
            ? InboxStrings.bubbleTemplate.tr()
            : InboxStrings.bubbleTemplateNamed.tr(args: <String>[name]),
      MessageKind.interactive =>
        name == null
            ? InboxStrings.bubbleButtons.tr()
            : InboxStrings.bubbleButtonsNamed.tr(args: <String>[name]),
      _ => null,
    };
  }
}
