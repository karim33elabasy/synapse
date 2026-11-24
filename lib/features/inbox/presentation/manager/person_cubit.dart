import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/params/inbox_params.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';
import 'package:synapse/features/tags/domain/usecases/tags_usecases.dart';

class PersonState extends Equatable {
  const PersonState({
    this.person,
    this.choices = const <TagEntity>[],
    this.loaded = false,
    this.busy = false,
  });

  final InboxPerson? person;

  /// The clinic's tags (the picker leaves out the archived and computed ones).
  final List<TagEntity> choices;
  final bool loaded;

  /// An online change (Do not message) is on its way.
  final bool busy;

  PersonState copyWith({InboxPerson? person, List<TagEntity>? choices, bool? loaded, bool? busy}) =>
      PersonState(
        person: person ?? this.person,
        choices: choices ?? this.choices,
        loaded: loaded ?? this.loaded,
        busy: busy ?? this.busy,
      );

  @override
  List<Object?> get props => <Object?>[person, choices, loaded, busy];
}

/// The person pane: who writes, their tags and the "Do not message" switch.
class PersonCubit extends Cubit<PersonState> {
  PersonCubit({
    required this.contactId,
    required this.watchInboxPersonUsecase,
    required this.watchTagCatalogueUsecase,
    required this.tagPersonUsecase,
    required this.untagPersonUsecase,
    required this.setDoNotMessageUsecase,
  }) : super(const PersonState());

  final String contactId;
  final WatchInboxPersonUsecase watchInboxPersonUsecase;
  final WatchTagCatalogueUsecase watchTagCatalogueUsecase;
  final TagPersonUsecase tagPersonUsecase;
  final UntagPersonUsecase untagPersonUsecase;
  final SetDoNotMessageUsecase setDoNotMessageUsecase;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    _subs
      ..add(
        watchInboxPersonUsecase(params: contactId).listen((Either<Failure, InboxPerson?> r) {
          r.fold((_) {}, (InboxPerson? p) {
            if (!isClosed) {
              emit(PersonState(person: p, choices: state.choices, loaded: true, busy: state.busy));
            }
          });
        }),
      )
      ..add(
        watchTagCatalogueUsecase(params: false).listen((Either<Failure, List<TagEntity>> r) {
          r.fold((_) {}, (List<TagEntity> c) {
            if (!isClosed) {
              emit(state.copyWith(choices: c));
            }
          });
        }),
      );
  }

  Future<Failure?> addTag(String tagId, {int? days}) async => (await tagPersonUsecase(
    params: PersonTagParams(contactId: contactId, tagId: tagId, days: days),
  )).fold((Failure f) => f, (_) => null);

  Future<Failure?> removeTag(String tagId) async => (await untagPersonUsecase(
    params: PersonTagParams(contactId: contactId, tagId: tagId),
  )).fold((Failure f) => f, (_) => null);

  /// Online: the change comes back through sync.
  Future<Failure?> setDoNotMessage({required bool value, String? reason}) async {
    emit(state.copyWith(busy: true));
    final Either<Failure, Unit> r = await setDoNotMessageUsecase(
      params: DoNotMessageParams(contactId: contactId, value: value, reason: reason),
    );
    if (isClosed) {
      return null;
    }
    emit(state.copyWith(busy: false));
    return r.fold((Failure f) => f, (_) => null);
  }

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
