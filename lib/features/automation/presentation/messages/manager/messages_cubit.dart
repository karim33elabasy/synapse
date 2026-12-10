import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/automation/domain/params/template_params.dart';
import 'package:synapse/features/automation/domain/rules/template_rules.dart';
import 'package:synapse/features/automation/domain/usecases/template_usecases.dart';

class MessagesState extends Equatable {
  const MessagesState({
    this.templates = const <MessageTemplateEntity>[],
    this.context = const TemplatesContext(),
    this.loaded = false,
    this.refreshing = false,
    this.failure,
  });

  /// One row per message (the version being sent, with a newer one attached).
  final List<MessageTemplateEntity> templates;
  final TemplatesContext context;
  final bool loaded;

  /// Meta's decisions are being read.
  final bool refreshing;

  /// The messages could not be read.
  final Failure? failure;

  MessagesState copyWith({
    List<MessageTemplateEntity>? templates,
    TemplatesContext? context,
    bool? loaded,
    bool? refreshing,
    Failure? Function()? failure,
  }) => MessagesState(
    templates: templates ?? this.templates,
    context: context ?? this.context,
    loaded: loaded ?? this.loaded,
    refreshing: refreshing ?? this.refreshing,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[templates, context, loaded, refreshing, failure];
}

/// Automation › Messages (specs/017 US2): the clinic's messages, live, and their changes.
class MessagesCubit extends Cubit<MessagesState> {
  MessagesCubit({
    required this.member,
    required this.watchTemplatesUsecase,
    required this.watchTemplatesContextUsecase,
    required this.saveTemplateUsecase,
    required this.submitTemplateUsecase,
    required this.refreshTemplatesUsecase,
    required this.deleteTemplateUsecase,
  }) : super(const MessagesState());

  /// Null where nothing is locked (tests and the gallery): everything is allowed.
  final CurrentMember? member;
  final WatchTemplatesUsecase watchTemplatesUsecase;
  final WatchTemplatesContextUsecase watchTemplatesContextUsecase;
  final SaveTemplateUsecase saveTemplateUsecase;
  final SubmitTemplateUsecase submitTemplateUsecase;
  final RefreshTemplatesUsecase refreshTemplatesUsecase;
  final DeleteTemplateUsecase deleteTemplateUsecase;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  bool get canManage => TemplateRules.canManage(member);

  void start() {
    _subs
      ..add(
        watchTemplatesUsecase(params: const NoParams())
            .listen((Either<Failure, List<MessageTemplateEntity>> r) {
              if (isClosed) {
                return;
              }
              r.fold(
                (Failure f) => emit(state.copyWith(loaded: true, failure: () => f)),
                (List<MessageTemplateEntity> t) =>
                    emit(state.copyWith(templates: _sorted(t), loaded: true, failure: () => null)),
              );
            }),
      )
      ..add(
        watchTemplatesContextUsecase(params: const NoParams())
            .listen((Either<Failure, TemplatesContext> r) {
              r.fold((_) {}, (TemplatesContext c) {
                if (!isClosed) {
                  emit(state.copyWith(context: c));
                }
              });
            }),
      );
  }

  /// Templates first, then conversation messages; each by name.
  static List<MessageTemplateEntity> _sorted(List<MessageTemplateEntity> t) =>
      List<MessageTemplateEntity>.of(t)..sort((MessageTemplateEntity a, MessageTemplateEntity b) {
        final int k = a.kind.index.compareTo(b.kind.index);
        return k != 0 ? k : a.nameIn('en').toLowerCase().compareTo(b.nameIn('en').toLowerCase());
      });

  /// The message as it stands now (after sync), by id, also when it is the newer version of a row.
  MessageTemplateEntity? byId(String id) {
    for (final MessageTemplateEntity t in state.templates) {
      if (t.id == id) {
        return t;
      }
      if (t.newerVersion?.id == id) {
        return t.newerVersion;
      }
    }
    return null;
  }

  /// Saves; returns the written row's id, or the failure.
  Future<Either<Failure, String>> save(SaveTemplateParams params) =>
      saveTemplateUsecase(params: params);

  /// Sends the saved message [id] to Meta, once the local write has reached the list.
  Future<Either<Failure, String>> submit(String id) async {
    MessageTemplateEntity? t = byId(id);
    if (t == null) {
      try {
        await stream
            .firstWhere((MessagesState _) => byId(id) != null)
            .timeout(const Duration(seconds: 3));
      } on TimeoutException {
        // Read what there is below.
      }
      t = byId(id);
    }
    if (t == null) {
      return const Left<Failure, String>(NotFoundFailure());
    }
    return submitTemplateUsecase(params: t);
  }

  Future<Failure?> delete(MessageTemplateEntity template) async =>
      (await deleteTemplateUsecase(params: template)).fold((Failure f) => f, (_) => null);

  /// Reads Meta's decisions of every template of the clinic.
  Future<Failure?> refreshAll() async {
    emit(state.copyWith(refreshing: true));
    final Either<Failure, int> r = await refreshTemplatesUsecase(params: null);
    if (!isClosed) {
      emit(state.copyWith(refreshing: false));
    }
    return r.fold((Failure f) => f, (_) => null);
  }

  @override
  Future<void> close() {
    for (final StreamSubscription<Object?> s in _subs) {
      s.cancel();
    }
    return super.close();
  }
}
