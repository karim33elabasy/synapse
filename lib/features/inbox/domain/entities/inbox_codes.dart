// The stored codes of the Inbox tables (data-model.md), each with a safe default.

/// How warm a person is (`contacts.temperature`).
enum InboxTemperature {
  hot('hot'),
  warm('warm'),
  cold('cold'),
  notInterested('not_interested'),
  unreachable('unreachable'),
  notYet('not_yet');

  const InboxTemperature(this.value);

  final String value;

  /// Null when the server has not worked it out yet.
  static InboxTemperature? fromValue(String? value) {
    for (final InboxTemperature t in values) {
      if (t.value == value) {
        return t;
      }
    }
    return null;
  }
}

/// Where the conversation happens (`channel_identities.channel`).
enum InboxChannel {
  whatsapp('whatsapp'),
  messenger('messenger'),
  instagram('instagram');

  const InboxChannel(this.value);

  final String value;

  /// Messenger and Instagram go through the Page: no number, no template, no "send by hand".
  bool get isMeta => this != InboxChannel.whatsapp;

  static InboxChannel fromValue(String? value) {
    for (final InboxChannel c in values) {
      if (c.value == value) {
        return c;
      }
    }
    return InboxChannel.whatsapp;
  }
}

/// Whether the number has WhatsApp (`channel_identities.wa_state`).
enum WaState {
  unknown('unknown'),
  confirmed('confirmed'),
  none('none');

  const WaState(this.value);

  final String value;

  static WaState fromValue(String? value) {
    for (final WaState s in values) {
      if (s.value == value) {
        return s;
      }
    }
    return WaState.unknown;
  }
}

/// How a person answers the clinic's messages (`channel_identities.engagement`).
enum Engagement {
  engaged('engaged'),
  readsNoReply('reads_no_reply'),
  doesNotRead('does_not_read'),
  unreachable('unreachable'),
  saidNo('said_no'),
  unknown('unknown');

  const Engagement(this.value);

  final String value;

  static Engagement fromValue(String? value) {
    for (final Engagement e in values) {
      if (e.value == value) {
        return e;
      }
    }
    return Engagement.unknown;
  }
}

/// `messages.kind`.
enum MessageKind {
  text('text'),
  image('image'),
  audio('audio'),
  video('video'),
  document('document'),
  button('button'),

  /// A template reviewed by Meta, sent by the Inbox or a flow (specs/017).
  template('template'),

  /// A conversation message with reply buttons (specs/017).
  interactive('interactive'),
  other('other');

  const MessageKind(this.value);

  final String value;

  bool get isMedia =>
      this == MessageKind.image ||
      this == MessageKind.audio ||
      this == MessageKind.video ||
      this == MessageKind.document;

  static MessageKind fromValue(String? value) {
    for (final MessageKind k in values) {
      if (k.value == value) {
        return k;
      }
    }
    return MessageKind.other;
  }
}

/// `messages.state`. Only moves forward on the server.
enum MessageState {
  received('received'),
  queued('queued'),
  sent('sent'),
  delivered('delivered'),
  read('read'),
  failed('failed'),
  manualPending('manual_pending'),
  manualSent('manual_sent');

  const MessageState(this.value);

  final String value;

  static MessageState fromValue(String? value) {
    for (final MessageState s in values) {
      if (s.value == value) {
        return s;
      }
    }
    return MessageState.received;
  }
}

/// The failure code a manual message gets when the person has no WhatsApp.
abstract final class InboxCodes {
  static const String manualNoWhatsapp = 'manual_no_whatsapp';

  /// The failure code of a manual message reception could not send ("Couldn't send"): the number's
  /// WhatsApp state is not touched.
  static const String manualNotSent = 'manual_not_sent';
  static const String sentViaManual = 'manual';
  static const String sentViaApi = 'api';
  static const String directionIn = 'in';
  static const String directionOut = 'out';
  static const String lifecycleLead = 'lead';
  static const String connected = 'connected';
  static const String broken = 'broken';
}
