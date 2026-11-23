import 'dart:typed_data';

import 'package:equatable/equatable.dart';

/// A media file fetched on request through `wa-send` (`media_url`). Never stored by Synapse; the
/// screen shows it and drops it.
class MediaFile extends Equatable {
  const MediaFile({required this.bytes, required this.mime});

  final Uint8List bytes;
  final String mime;

  bool get isImage => mime.startsWith('image/');

  @override
  List<Object?> get props => <Object?>[bytes.length, mime];
}

/// How the clinic's WhatsApp stands for the Inbox (`channel_connections`).
class InboxConnection extends Equatable {
  const InboxConnection({
    this.connected = false,
    this.broken = false,
    this.brokenReason,
    this.manualDailyLimit = 50,
  });

  final bool connected;
  final bool broken;

  /// `token_expired`, `signature_failed`, `number_removed`, `payment_missing`.
  final String? brokenReason;
  final int manualDailyLimit;

  /// No connection row synced (never connected).
  static const InboxConnection none = InboxConnection();

  @override
  List<Object?> get props => <Object?>[connected, broken, brokenReason, manualDailyLimit];
}

/// A new inbound message the notices have not told this PC about yet.
class InboundNotice extends Equatable {
  const InboundNotice({
    required this.messageId,
    required this.conversationId,
    required this.from,
    required this.text,
    required this.occurredAt,
  });

  final String messageId;
  final String conversationId;

  /// The person's name, or the number.
  final String from;

  /// The first words (or empty for media).
  final String text;
  final DateTime occurredAt;

  @override
  List<Object?> get props => <Object?>[messageId, conversationId, from, text, occurredAt];
}

/// A manual message written on this PC, waiting for "Did the message go?".
class ManualDraft extends Equatable {
  const ManualDraft({required this.messageId, required this.links});

  final String messageId;

  /// The WhatsApp links to try, in order (`whatsapp://send`, then `https://wa.me`).
  final List<Uri> links;

  @override
  List<Object?> get props => <Object?>[messageId, links];
}
