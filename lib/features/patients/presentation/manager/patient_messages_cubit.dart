import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:uuid/uuid.dart';

class PatientMessagesState extends Equatable {
  const PatientMessagesState({
    this.messages = const <MessageEntity>[],
    this.conversationId,
    this.loaded = false,
    this.manualLeft = 0,
  });

  /// Newest first, at most three.
  final List<MessageEntity> messages;
  final String? conversationId;
  final bool loaded;

  /// Manual messages the clinic may still send today.
  final int manualLeft;

  PatientMessagesState copyWith({
    List<MessageEntity>? messages,
    String? Function()? conversationId,
    bool? loaded,
    int? manualLeft,
  }) => PatientMessagesState(
    messages: messages ?? this.messages,
    conversationId: conversationId == null ? this.conversationId : conversationId(),
    loaded: loaded ?? this.loaded,
    manualLeft: manualLeft ?? this.manualLeft,
  );

  @override
  List<Object?> get props => <Object?>[messages, conversationId, loaded, manualLeft];
}

/// **Send by hand** from the profile (specs/016 T048): the same use cases as the thread's.
class PatientManualActions {
  const PatientManualActions({
    required this.watchManualLeft,
    required this.startManual,
    required this.openWhatsapp,
    required this.finishManual,
    this.takeManualNote,
  });

  final WatchManualLeftUsecase watchManualLeft;
  final StartManualMessageUsecase startManual;
  final OpenWhatsappUsecase openWhatsapp;
  final FinishManualMessageUsecase finishManual;
  final TakeManualNoteUsecase? takeManualNote;
}

/// The profile's "Messages" section (specs/016 T028): the person's last three WhatsApp messages
/// and their conversation. Provided by the route only for members who see the Inbox.
class PatientMessagesCubit extends Cubit<PatientMessagesState> {
  PatientMessagesCubit({
    required this.watchPersonMessagesUsecase,
    required this.watchPersonConversationUsecase,
    this.manual,
  }) : super(const PatientMessagesState());

  final WatchPersonMessagesUsecase watchPersonMessagesUsecase;
  final WatchPersonConversationUsecase watchPersonConversationUsecase;

  /// Null for a member who may not reply (`inbox.reply`): no **Send by hand**.
  final PatientManualActions? manual;

  static const Uuid _uuid = Uuid();
  String? _contactId;

  bool get canSendByHand => manual != null;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void watch(String contactId) {
    _contactId = contactId;
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    _subs
      ..clear()
      ..add(
        watchPersonMessagesUsecase(params: contactId)
            .listen((Either<Failure, List<MessageEntity>> r) {
              r.fold((_) {}, (List<MessageEntity> m) {
                if (!isClosed) {
                  emit(state.copyWith(messages: m, loaded: true));
                }
              });
            }),
      )
      ..add(
        watchPersonConversationUsecase(params: contactId).listen((Either<Failure, String?> r) {
          r.fold((_) {}, (String? id) {
            if (!isClosed) {
              emit(state.copyWith(conversationId: () => id));
            }
          });
        }),
      );
    final PatientManualActions? m = manual;
    if (m != null) {
      _subs.add(
        m.watchManualLeft(params: const NoParams()).listen((Either<Failure, int> r) {
          r.fold((_) {}, (int n) {
            if (!isClosed) {
              emit(state.copyWith(manualLeft: n));
            }
          });
        }),
      );
    }
  }

  /// True the first time on this PC: the dialog shows the note about the clinic's number.
  Future<bool> takeManualNote() async {
    final TakeManualNoteUsecase? u = manual?.takeManualNote;
    return u == null ? false : (await u(params: const NoParams())).getOrElse(() => false);
  }

  /// Writes the manual message on this PC (offline too) and opens WhatsApp with it on [phone].
  Future<Either<Failure, ManualDraft>> startManual(String text, {required String phone}) async {
    final PatientManualActions? m = manual;
    final String? contactId = _contactId;
    if (m == null || contactId == null) {
      return const Left<Failure, ManualDraft>(NotFoundFailure());
    }
    final Either<Failure, ManualDraft> r = await m.startManual(
      params: ManualParams(
        messageId: _uuid.v4(),
        conversationId: state.conversationId,
        contactId: contactId,
        phone: phone,
        text: text,
      ),
    );
    final ManualDraft? d = r.fold((_) => null, (ManualDraft d) => d);
    if (d != null) {
      final Either<Failure, Unit> opened = await m.openWhatsapp(params: d.links);
      if (opened.isLeft()) {
        return opened.fold(Left<Failure, ManualDraft>.new, (_) => Right<Failure, ManualDraft>(d));
      }
    }
    return r;
  }

  Future<Either<Failure, Unit>> finishManual(
    String messageId, {
    required bool sent,
    bool notSent = false,
  }) async {
    final PatientManualActions? m = manual;
    if (m == null) {
      return const Left<Failure, Unit>(NotFoundFailure());
    }
    return m.finishManual(
      params: FinishManualParams(messageId: messageId, sent: sent, notSent: notSent),
    );
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
