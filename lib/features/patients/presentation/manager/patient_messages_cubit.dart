import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';

class PatientMessagesState extends Equatable {
  const PatientMessagesState({
    this.messages = const <MessageEntity>[],
    this.conversationId,
    this.loaded = false,
  });

  /// Newest first, at most three.
  final List<MessageEntity> messages;
  final String? conversationId;
  final bool loaded;

  @override
  List<Object?> get props => <Object?>[messages, conversationId, loaded];
}

/// The profile's "Messages" section (specs/016 T028): the person's last three WhatsApp messages
/// and their conversation. Provided by the route only for members who see the Inbox.
class PatientMessagesCubit extends Cubit<PatientMessagesState> {
  PatientMessagesCubit({
    required this.watchPersonMessagesUsecase,
    required this.watchPersonConversationUsecase,
  }) : super(const PatientMessagesState());

  final WatchPersonMessagesUsecase watchPersonMessagesUsecase;
  final WatchPersonConversationUsecase watchPersonConversationUsecase;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void watch(String contactId) {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    _subs
      ..clear()
      ..add(
        watchPersonMessagesUsecase(params: contactId).listen((
          Either<Failure, List<MessageEntity>> r,
        ) {
          r.fold((_) {}, (List<MessageEntity> m) {
            if (!isClosed) {
              emit(
                PatientMessagesState(
                  messages: m,
                  conversationId: state.conversationId,
                  loaded: true,
                ),
              );
            }
          });
        }),
      )
      ..add(
        watchPersonConversationUsecase(params: contactId).listen((Either<Failure, String?> r) {
          r.fold((_) {}, (String? id) {
            if (!isClosed) {
              emit(
                PatientMessagesState(
                  messages: state.messages,
                  conversationId: id,
                  loaded: state.loaded,
                ),
              );
            }
          });
        }),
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
