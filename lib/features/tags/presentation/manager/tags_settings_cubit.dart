import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';
import 'package:synapse/features/tags/domain/rules/tag_rules.dart';
import 'package:synapse/features/tags/domain/usecases/tags_usecases.dart';

class TagsSettingsState extends Equatable {
  const TagsSettingsState({
    this.tags = const <TagEntity>[],
    this.specialties = const <TagSpecialty>[],
    this.showArchived = false,
    this.loaded = false,
    this.failure,
  });

  /// The catalogue: clinic and Synapse tags, system tags, then computed ones.
  final List<TagEntity> tags;
  final List<TagSpecialty> specialties;
  final bool showArchived;
  final bool loaded;

  /// The catalogue could not be read.
  final Failure? failure;

  TagsSettingsState copyWith({
    List<TagEntity>? tags,
    List<TagSpecialty>? specialties,
    bool? showArchived,
    bool? loaded,
    Failure? Function()? failure,
  }) => TagsSettingsState(
    tags: tags ?? this.tags,
    specialties: specialties ?? this.specialties,
    showArchived: showArchived ?? this.showArchived,
    loaded: loaded ?? this.loaded,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[tags, specialties, showArchived, loaded, failure];
}

/// Settings › Tags: the catalogue, live, and its changes (`tags.manage`).
class TagsSettingsCubit extends Cubit<TagsSettingsState> {
  TagsSettingsCubit({
    required this.member,
    required this.watchTagCatalogueUsecase,
    required this.saveTagUsecase,
    required this.setTagArchivedUsecase,
    required this.loadTagSpecialtiesUsecase,
  }) : super(const TagsSettingsState());

  /// Null where nothing is locked (tests and the gallery): everything is allowed.
  final CurrentMember? member;
  final WatchTagCatalogueUsecase watchTagCatalogueUsecase;
  final SaveTagUsecase saveTagUsecase;
  final SetTagArchivedUsecase setTagArchivedUsecase;
  final LoadTagSpecialtiesUsecase loadTagSpecialtiesUsecase;

  StreamSubscription<Object?>? _sub;

  bool get canManage => member == null || TagRules.canManage(member);

  void start() {
    _watch();
    unawaited(
      loadTagSpecialtiesUsecase(params: const NoParams())
          .then((Either<Failure, List<TagSpecialty>> r) {
            r.fold((_) {}, (List<TagSpecialty> s) {
              if (!isClosed) {
                emit(state.copyWith(specialties: s));
              }
            });
          }),
    );
  }

  void _watch() {
    _sub?.cancel();
    _sub = watchTagCatalogueUsecase(params: state.showArchived)
        .listen((Either<Failure, List<TagEntity>> r) {
          if (isClosed) {
            return;
          }
          r.fold(
            (Failure f) => emit(state.copyWith(loaded: true, failure: () => f)),
            (List<TagEntity> t) => emit(state.copyWith(tags: t, loaded: true, failure: () => null)),
          );
        });
  }

  void setShowArchived(bool value) {
    if (value == state.showArchived) {
      return;
    }
    emit(state.copyWith(showArchived: value));
    _watch();
  }

  Future<Failure?> save(SaveTagParams params) async =>
      (await saveTagUsecase(params: params)).fold((Failure f) => f, (_) => null);

  Future<Failure?> setArchived(String id, {required bool archived}) async =>
      (await setTagArchivedUsecase(
        params: ArchiveTagParams(id: id, archived: archived),
      )).fold((Failure f) => f, (_) => null);

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
