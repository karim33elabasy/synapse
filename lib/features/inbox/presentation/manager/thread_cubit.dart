import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/usecases/template_usecases.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/failures/inbox_failures.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_actions.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_state.dart';
import 'package:uuid/uuid.dart';

export 'package:synapse/features/inbox/presentation/manager/thread_state.dart';

/// One open conversation: its messages, sending, older pages, media and the manual flow.
class ThreadCubit extends Cubit<ThreadState> {
  ThreadCubit({required this.conversationId, required this.clock, required this.actions})
    : super(ThreadState(now: clock.now()));

  final String conversationId;
  final ClockService clock;
  final ThreadActions actions;

  static const Uuid _uuid = Uuid();
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  Timer? _tick;

  void _emit(ThreadState s) {
    if (!isClosed) {
      emit(s);
    }
  }

  void start() {
    _subs
      ..add(
        actions.watchConversation(params: conversationId).listen((
          Either<Failure, ConversationEntity?> r,
        ) {
          r.fold((Failure f) => _emit(state.copyWith(failure: f, loaded: true)), (
            ConversationEntity? c,
          ) {
            if (c == null) {
              _emit(state.copyWith(missing: true, loaded: true));
              return;
            }
            _emit(state.copyWith(conversation: c, loaded: true, missing: false));
            if (c.unreadCount > 0) {
              unawaited(actions.markRead(params: conversationId));
            }
          });
        }),
      )
      ..add(
        actions.watchThread(params: conversationId).listen((
          Either<Failure, List<MessageEntity>> r,
        ) {
          r.fold((Failure f) => _emit(state.copyWith(failure: f)), (List<MessageEntity> rows) {
            final Set<String> arrived = <String>{for (final MessageEntity m in rows) m.id};
            _emit(
              state.copyWith(
                synced: rows,
                // A reply that came back through sync takes the place of its local copy.
                pending: state.pending.where((MessageEntity m) => !arrived.contains(m.id)).toList(),
              ),
            );
          });
        }),
      )
      ..add(
        actions.watchOnline(params: const NoParams()).listen((Either<Failure, bool> r) {
          r.fold((_) {}, (bool on) => _emit(state.copyWith(online: on)));
        }),
      )
      ..add(
        actions.watchConnection(params: const NoParams()).listen((
          Either<Failure, InboxConnection> r,
        ) {
          r.fold((_) {}, (InboxConnection c) => _emit(state.copyWith(connection: c)));
        }),
      )
      ..add(
        actions.watchManualLeft(params: const NoParams()).listen((Either<Failure, int> r) {
          r.fold((_) {}, (int n) => _emit(state.copyWith(manualLeft: n)));
        }),
      );
    _tick = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _emit(state.copyWith(now: clock.now())),
    );
  }

  /// Sends [text]; null when it went (or failed in a way the bubble shows). [NeedsInternetFailure]
  /// writes nothing, so the composer keeps the text.
  Future<Failure?> send(String text) => _send(_uuid.v4(), text.trim());

  /// The conversation message each local reply with buttons was sent from, so "Send again" keeps them.
  final Map<String, MessageTemplateEntity> _sessions = <String, MessageTemplateEntity>{};

  /// Sends a conversation message with its reply buttons (specs/017 R5) while the window is open.
  Future<Failure?> sendSession(MessageTemplateEntity template, String text) {
    final String clientId = _uuid.v4();
    _sessions[clientId] = template;
    return _send(clientId, text.trim());
  }

  /// Sends an approved template when the window is closed (specs/017 FR-023). A refusal is returned (the sheet
  /// shows it and keeps the values); nothing stays behind as a failed bubble.
  Future<Failure?> sendTemplate(
    MessageTemplateEntity template,
    Map<String, String> values,
    String preview,
  ) async {
    final SendTemplateUsecase? send = actions.sendTemplate;
    if (send == null) {
      return const NotAllowedFailure();
    }
    if (!state.online) {
      return const NeedsInternetFailure();
    }
    final String clientId = _uuid.v4();
    final MessageEntity local = MessageEntity(
      id: clientId,
      conversationId: conversationId,
      ours: true,
      occurredAt: clock.now().toUtc(),
      kind: MessageKind.template,
      body: preview,
      state: MessageState.queued,
      templateNameEn: template.nameEn,
      templateNameAr: template.nameAr,
      buttons: _quickReplies(template),
    );
    _emit(state.copyWith(pending: <MessageEntity>[..._without(clientId), local]));
    final Either<Failure, MessageEntity> r = await send(
      params: SendTemplateParams(
        conversationId: conversationId,
        clientId: clientId,
        templateId: template.id,
        values: values,
        preview: preview,
      ),
    );
    if (isClosed) {
      return null;
    }
    return r.fold(
      (Failure f) {
        _emit(state.copyWith(pending: _without(clientId)));
        return f;
      },
      (MessageEntity sent) {
        _replace(local.copyWith(state: sent.state));
        return null;
      },
    );
  }

  /// Template sending is set up on this PC (Automation's messages are available).
  bool get canUseTemplates => actions.watchTemplates != null && actions.sendTemplate != null;

  /// The clinic's sendable messages of [kind], live (approved templates, or conversation messages).
  Stream<List<MessageTemplateEntity>> templates(TemplateKind kind) {
    final WatchSendableTemplatesUsecase? watch = actions.watchTemplates;
    if (watch == null) {
      return Stream<List<MessageTemplateEntity>>.value(const <MessageTemplateEntity>[]);
    }
    return watch(params: kind).map(
      (Either<Failure, List<MessageTemplateEntity>> r) =>
          r.fold((_) => const <MessageTemplateEntity>[], (List<MessageTemplateEntity> t) => t),
    );
  }

  /// This person's values for the variables (names, the clinic, the branch); empty when unknown.
  Future<Map<String, String>> templateValues() async {
    final TemplateValuesUsecase? values = actions.templateValues;
    if (values == null) {
      return const <String, String>{};
    }
    final Map<String, String> v = (await values(
      params: state.conversation?.contactId,
    )).fold((_) => const <String, String>{}, (Map<String, String> v) => v);
    final String? name = state.conversation?.name?.trim();
    return <String, String>{
      if (name != null && name.isNotEmpty) 'patient_name': name,
      if (name != null && name.isNotEmpty) 'first_name': name.split(RegExp(r'\s+')).first,
      ...v,
    };
  }

  static List<String> _quickReplies(MessageTemplateEntity t) => <String>[
    for (final TemplateButton b in t.buttons)
      if (b.type == TemplateButtonType.quickReply) b.text,
  ];

  /// The replies of this conversation go out one after the other, in the order they were written:
  /// the composer never waits, each bubble shows sending / sent / failed.
  Future<void> _line = Future<void>.value();

  Future<T> _inOrder<T>(Future<T> Function() job) {
    final Future<T> r = _line.then((_) => job());
    _line = r.then<void>((_) {}, onError: (Object _) {});
    return r;
  }

  /// Puts the bubble up at once and queues the send. Offline nothing is written (the composer gets
  /// the text back); any other refusal leaves a failed bubble with **Send again**.
  Future<Failure?> _send(String clientId, String text) async {
    if (!state.online) {
      return const NeedsInternetFailure();
    }
    final MessageTemplateEntity? session = _sessions[clientId];
    final MessageEntity local = MessageEntity(
      id: clientId,
      conversationId: conversationId,
      ours: true,
      occurredAt: clock.now().toUtc(),
      kind: session == null ? MessageKind.text : MessageKind.interactive,
      body: text,
      state: MessageState.queued,
      templateNameEn: session?.nameEn,
      templateNameAr: session?.nameAr,
      buttons: session == null ? const <String>[] : _quickReplies(session),
    );
    _emit(state.copyWith(pending: <MessageEntity>[..._without(clientId), local]));
    return _inOrder(() async {
      final Either<Failure, MessageEntity> r = await actions.sendReply(
        params: ReplyParams(
          conversationId: conversationId,
          clientId: clientId,
          text: text,
          templateId: session?.id,
        ),
      );
      if (isClosed) {
        return null;
      }
      return r.fold(
        (Failure f) {
          if (f is NeedsInternetFailure) {
            // The line dropped before it went: nothing was written, the text goes back to the box.
            _emit(state.copyWith(pending: _without(clientId)));
            return f;
          }
          _replace(
            local.copyWith(
              state: MessageState.failed,
              failureCode: f is InboxSendFailure ? f.code : InboxSendFailure.sendFailed,
            ),
          );
          return f is InboxSendFailure ? null : f;
        },
        (MessageEntity sent) {
          _replace(local.copyWith(state: sent.state));
          return null;
        },
      );
    });
  }

  List<MessageEntity> _without(String id) =>
      state.pending.where((MessageEntity m) => m.id != id).toList();

  void _replace(MessageEntity m) {
    if (state.synced.any((MessageEntity s) => s.id == m.id)) {
      _emit(state.copyWith(pending: _without(m.id)));
      return;
    }
    _emit(state.copyWith(pending: <MessageEntity>[..._without(m.id), m]));
  }

  /// "Send again": a reply that failed here is tried with the same client id (the same row); a
  /// message the server marked failed goes again as a new one.
  Future<Failure?> sendAgain(MessageEntity m) async {
    if (state.pending.any((MessageEntity p) => p.id == m.id)) {
      return _send(m.id, m.body);
    }
    if (!state.online) {
      return const NeedsInternetFailure();
    }
    final String clientId = _uuid.v4();
    final MessageEntity local = MessageEntity(
      id: clientId,
      conversationId: conversationId,
      ours: true,
      occurredAt: clock.now().toUtc(),
      body: m.body,
      state: MessageState.queued,
    );
    _emit(state.copyWith(pending: <MessageEntity>[...state.pending, local]));
    final Either<Failure, MessageEntity> r = await _inOrder(
      () => actions.resend(
        params: ResendParams(messageId: m.id, clientId: clientId),
      ),
    );
    if (isClosed) {
      return null;
    }
    return r.fold(
      (Failure f) {
        _emit(state.copyWith(pending: _without(clientId)));
        return f;
      },
      (MessageEntity sent) {
        _replace(local.copyWith(state: sent.state));
        return null;
      },
    );
  }

  /// Online: the page of 50 before the oldest message shown.
  Future<Failure?> loadEarlier() async {
    final List<MessageEntity> all = state.messages;
    if (state.loadingEarlier || state.earlierDone) {
      return null;
    }
    _emit(state.copyWith(loadingEarlier: true));
    final Either<Failure, List<MessageEntity>> r = await actions.loadEarlier(
      params: (
        conversationId: conversationId,
        before: all.isEmpty ? clock.now().toUtc() : all.first.occurredAt,
      ),
    );
    if (isClosed) {
      return null;
    }
    return r.fold(
      (Failure f) {
        _emit(state.copyWith(loadingEarlier: false));
        return f;
      },
      (List<MessageEntity> older) {
        _emit(
          state.copyWith(
            loadingEarlier: false,
            earlier: <MessageEntity>[...older, ...state.earlier],
            earlierDone: older.isEmpty,
          ),
        );
        return null;
      },
    );
  }

  Future<Either<Failure, MediaFile>> fetchMedia(String messageId) =>
      actions.openMedia(params: messageId);

  Future<Either<Failure, Unit>> openExternally(MediaFile file) =>
      actions.openMediaExternally(params: file);

  /// Writes a manual message and opens WhatsApp with it.
  Future<Either<Failure, ManualDraft>> startManual(String text) async {
    final ConversationEntity? c = state.conversation;
    final String? contactId = c?.contactId;
    if (c == null || contactId == null) {
      return const Left<Failure, ManualDraft>(NotFoundFailure());
    }
    final Either<Failure, ManualDraft> r = await actions.startManual(
      params: ManualParams(
        messageId: _uuid.v4(),
        conversationId: c.id,
        contactId: contactId,
        phone: c.address,
        text: text,
      ),
    );
    final ManualDraft? d = r.fold((_) => null, (ManualDraft d) => d);
    if (d != null) {
      final Either<Failure, Unit> opened = await actions.openWhatsapp(params: d.links);
      if (opened.isLeft()) {
        return opened.fold(Left<Failure, ManualDraft>.new, (_) => Right<Failure, ManualDraft>(d));
      }
    }
    return r;
  }

  /// True the first time on this PC: the manual dialog shows the note about the clinic's number.
  Future<bool> takeManualNote() async {
    final TakeManualNoteUsecase? u = actions.takeManualNote;
    if (u == null) {
      return false;
    }
    return (await u(params: const NoParams())).getOrElse(() => false);
  }

  Future<Either<Failure, Unit>> finishManual(
    String messageId, {
    required bool sent,
    bool notSent = false,
  }) => actions.finishManual(
    params: FinishManualParams(messageId: messageId, sent: sent, notSent: notSent),
  );

  Future<Either<Failure, Unit>> answerPhone({required bool yes}) => actions.answerPendingPhone(
    params: PendingPhoneParams(conversationId: conversationId, yes: yes),
  );

  Future<Either<Failure, Unit>> attach(String? contactId) => actions.attach(
    params: AttachParams(conversationId: conversationId, contactId: contactId),
  );

  @override
  Future<void> close() async {
    _tick?.cancel();
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
