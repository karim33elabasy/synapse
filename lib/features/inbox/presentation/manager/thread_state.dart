import 'package:equatable/equatable.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';

class ThreadState extends Equatable {
  const ThreadState({
    required this.now,
    this.conversation,
    this.synced = const <MessageEntity>[],
    this.earlier = const <MessageEntity>[],
    this.pending = const <MessageEntity>[],
    this.online = false,
    this.connection = InboxConnection.none,
    this.manualLeft = 0,
    this.loaded = false,
    this.missing = false,
    this.loadingEarlier = false,
    this.earlierDone = false,
    this.failure,
  });

  final DateTime now;
  final ConversationEntity? conversation;

  /// The messages on this PC (the last 30 days), oldest first.
  final List<MessageEntity> synced;

  /// Older pages fetched online.
  final List<MessageEntity> earlier;

  /// Replies sent from this screen that sync has not brought back yet (or that failed here).
  final List<MessageEntity> pending;
  final bool online;
  final InboxConnection connection;
  final int manualLeft;
  final bool loaded;

  /// The conversation is not on this PC (a stale link).
  final bool missing;
  final bool loadingEarlier;

  /// The server has nothing older.
  final bool earlierDone;
  final Failure? failure;

  /// Everything to show, oldest first, each message once.
  List<MessageEntity> get messages {
    final Set<String> seen = <String>{};
    final List<MessageEntity> out = <MessageEntity>[];
    for (final MessageEntity m in <MessageEntity>[...earlier, ...synced, ...pending]) {
      if (seen.add(m.id)) {
        out.add(m);
      }
    }
    out.sort((MessageEntity a, MessageEntity b) {
      final int c = a.occurredAt.compareTo(b.occurredAt);
      return c != 0 ? c : a.id.compareTo(b.id);
    });
    return out;
  }

  ThreadState copyWith({
    DateTime? now,
    ConversationEntity? conversation,
    List<MessageEntity>? synced,
    List<MessageEntity>? earlier,
    List<MessageEntity>? pending,
    bool? online,
    InboxConnection? connection,
    int? manualLeft,
    bool? loaded,
    bool? missing,
    bool? loadingEarlier,
    bool? earlierDone,
    Failure? failure,
  }) => ThreadState(
    now: now ?? this.now,
    conversation: conversation ?? this.conversation,
    synced: synced ?? this.synced,
    earlier: earlier ?? this.earlier,
    pending: pending ?? this.pending,
    online: online ?? this.online,
    connection: connection ?? this.connection,
    manualLeft: manualLeft ?? this.manualLeft,
    loaded: loaded ?? this.loaded,
    missing: missing ?? this.missing,
    loadingEarlier: loadingEarlier ?? this.loadingEarlier,
    earlierDone: earlierDone ?? this.earlierDone,
    failure: failure ?? this.failure,
  );

  @override
  List<Object?> get props => <Object?>[
    now,
    conversation,
    synced,
    earlier,
    pending,
    online,
    connection,
    manualLeft,
    loaded,
    missing,
    loadingEarlier,
    earlierDone,
    failure,
  ];
}

/// Whether a conversation can take a typed reply now, and if not, why (in order of the contract).
/// Why the composer cannot send now. [metaWindowClosed]: Messenger/Instagram after 24 hours (no template,
/// no sending by hand there); WhatsApp's [windowClosed] offers a template and **Send by hand**.
enum ComposerBlock {
  none,
  noPermission,
  notConnected,
  doNotMessage,
  noWhatsapp,
  windowClosed,
  metaWindowClosed,
}

extension ThreadStateComposer on ThreadState {
  ComposerBlock block({required bool canReply, required bool windowOpen}) {
    final ConversationEntity? c = conversation;
    if (!canReply) {
      return ComposerBlock.noPermission;
    }
    // The WhatsApp connection says nothing about the Page: Messenger and Instagram are checked on send.
    final bool meta = c != null && c.channel.isMeta;
    if (!meta && !connection.connected) {
      return ComposerBlock.notConnected;
    }
    if (c != null && c.doNotMessage) {
      return ComposerBlock.doNotMessage;
    }
    if (!meta && c != null && c.waState == WaState.none) {
      return ComposerBlock.noWhatsapp;
    }
    if (!windowOpen) {
      return meta ? ComposerBlock.metaWindowClosed : ComposerBlock.windowClosed;
    }
    return ComposerBlock.none;
  }
}
