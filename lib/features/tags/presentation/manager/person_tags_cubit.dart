import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';
import 'package:synapse/features/tags/domain/usecases/tags_usecases.dart';

class PersonTagsState extends Equatable {
  const PersonTagsState({
    this.tags = const <PersonTagEntity>[],
    this.catalogue = const <TagEntity>[],
    this.loaded = false,
  });

  /// What the person carries now (stored, then computed).
  final List<PersonTagEntity> tags;

  /// The clinic's tags, for the picker.
  final List<TagEntity> catalogue;
  final bool loaded;

  Set<String> get ids => <String>{for (final PersonTagEntity t in tags) t.tagId};

  PersonTagsState copyWith({
    List<PersonTagEntity>? tags,
    List<TagEntity>? catalogue,
    bool? loaded,
  }) => PersonTagsState(
    tags: tags ?? this.tags,
    catalogue: catalogue ?? this.catalogue,
    loaded: loaded ?? this.loaded,
  );

  @override
  List<Object?> get props => <Object?>[tags, catalogue, loaded];
}

/// One person's tags, live, with the picker's choices; adds and removes work offline.
class PersonTagsCubit extends Cubit<PersonTagsState> {
  PersonTagsCubit({
    required this.contactId,
    required this.watchPersonTagsUsecase,
    required this.watchTagCatalogueUsecase,
    required this.tagPersonUsecase,
    required this.untagPersonUsecase,
  }) : super(const PersonTagsState());

  final String contactId;
  final WatchPersonTagsUsecase watchPersonTagsUsecase;
  final WatchTagCatalogueUsecase watchTagCatalogueUsecase;
  final TagPersonUsecase tagPersonUsecase;
  final UntagPersonUsecase untagPersonUsecase;

  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];

  void start() {
    _subs
      ..add(
        watchPersonTagsUsecase(params: contactId)
            .listen((Either<Failure, List<PersonTagEntity>> r) {
              r.fold((_) {}, (List<PersonTagEntity> t) {
                if (!isClosed) {
                  emit(state.copyWith(tags: t, loaded: true));
                }
              });
            }),
      )
      ..add(
        watchTagCatalogueUsecase(params: false).listen((Either<Failure, List<TagEntity>> r) {
          r.fold((_) {}, (List<TagEntity> c) {
            if (!isClosed) {
              emit(state.copyWith(catalogue: c));
            }
          });
        }),
      );
  }

  Future<Failure?> add(String tagId, {int? days}) async => (await tagPersonUsecase(
    params: PersonTagParams(contactId: contactId, tagId: tagId, days: days),
  )).fold((Failure f) => f, (_) => null);

  Future<Failure?> remove(String tagId) async => (await untagPersonUsecase(
    params: PersonTagParams(contactId: contactId, tagId: tagId),
  )).fold((Failure f) => f, (_) => null);

  @override
  Future<void> close() async {
    for (final StreamSubscription<Object?> s in _subs) {
      await s.cancel();
    }
    return super.close();
  }
}
