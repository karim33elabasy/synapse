import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/timeline_entry.dart';
import 'package:synapse/features/patients/domain/usecases/timeline_usecases.dart';

sealed class TimelineState extends Equatable {
  const TimelineState();
  @override
  List<Object?> get props => <Object?>[];
}

class LoadingTimelineState extends TimelineState {
  const LoadingTimelineState();
}

class FailureTimelineState extends TimelineState {
  const FailureTimelineState(this.failure);
  final Failure failure;
  @override
  List<Object?> get props => <Object?>[failure];
}

class LoadedTimelineState extends TimelineState {
  const LoadedTimelineState({
    required this.entries,
    required this.groups,
    required this.hasMore,
    this.loadingMore = false,
  });

  final List<TimelineEntry> entries;
  final Set<TimelineGroup> groups;
  final bool hasMore;
  final bool loadingMore;

  @override
  List<Object?> get props => <Object?>[entries, groups, hasMore, loadingMore];
}

/// Pages through a patient's history, newest first. Changing the filter restarts it.
class TimelineCubit extends Cubit<TimelineState> {
  TimelineCubit({required this.loadTimelinePageUsecase, this.readSavedFilter, this.saveFilter})
    : super(const LoadingTimelineState());

  final LoadTimelinePageUsecase loadTimelinePageUsecase;

  /// Reads the filter this PC last used (device_settings), as comma-separated group values.
  final Future<String?> Function()? readSavedFilter;

  /// Remembers the filter on this PC; an empty string means "all".
  final Future<void> Function(String value)? saveFilter;

  static const String settingsKey = 'timeline_filter';

  bool _restored = false;

  String? _patientId;
  bool _withAudit = false;
  Set<TimelineGroup> _groups = TimelineGroup.values.toSet();
  TimelineCursor? _cursor;
  int _token = 0;

  Future<void> load({
    required String patientId,
    bool withAudit = false,
    Set<TimelineGroup>? groups,
  }) async {
    _patientId = patientId;
    _withAudit = withAudit;
    if (groups != null) {
      _groups = groups;
    } else if (!_restored) {
      _groups = decodeGroups(await _readSaved());
    }
    _restored = true;
    _cursor = null;
    return _fetch(append: const <TimelineEntry>[]);
  }

  Future<String?> _readSaved() async {
    final Future<String?> Function()? read = readSavedFilter;
    if (read == null) {
      return null;
    }
    try {
      return await read();
    } on Object {
      return null;
    }
  }

  /// Comma-separated group values; empty or unknown means every group.
  static Set<TimelineGroup> decodeGroups(String? raw) {
    final Set<TimelineGroup> out = <TimelineGroup>{
      for (final String v in (raw ?? '').split(','))
        for (final TimelineGroup g in TimelineGroup.values)
          if (g.value == v.trim()) g,
    };
    return out.isEmpty ? TimelineGroup.values.toSet() : out;
  }

  static String encodeGroups(Set<TimelineGroup> groups) =>
      groups.length == TimelineGroup.values.length
      ? ''
      : (groups.map((TimelineGroup g) => g.value).toList()..sort()).join(',');

  /// Show only [groups]; an empty set shows everything.
  Future<void> filter(Set<TimelineGroup> groups) {
    final String? id = _patientId;
    if (id == null) {
      return Future<void>.value();
    }
    _groups = groups.isEmpty ? TimelineGroup.values.toSet() : groups;
    _cursor = null;
    final Future<void> Function(String value)? save = saveFilter;
    if (save != null) {
      unawaited(save(encodeGroups(_groups)).catchError((Object _) {}));
    }
    return _fetch(append: const <TimelineEntry>[]);
  }

  /// Try the current page again after a failure.
  Future<void> retry() {
    if (_patientId == null) {
      return Future<void>.value();
    }
    _cursor = null;
    return _fetch(append: const <TimelineEntry>[]);
  }

  Future<void> loadMore() {
    final TimelineState s = state;
    if (s is! LoadedTimelineState || !s.hasMore || s.loadingMore || _cursor == null) {
      return Future<void>.value();
    }
    emit(
      LoadedTimelineState(entries: s.entries, groups: s.groups, hasMore: true, loadingMore: true),
    );
    return _fetch(append: s.entries);
  }

  Future<void> _fetch({required List<TimelineEntry> append}) async {
    final String? id = _patientId;
    if (id == null) {
      return;
    }
    final int mine = ++_token;
    if (append.isEmpty) {
      emit(const LoadingTimelineState());
    }
    final Either<Failure, TimelinePage> r = await loadTimelinePageUsecase(
      params: TimelinePageParams(
        patientId: id,
        groups: _groups,
        withAudit: _withAudit,
        cursor: _cursor,
      ),
    );
    if (isClosed || mine != _token) {
      return;
    }
    r.fold(
      (Failure f) {
        if (append.isEmpty) {
          emit(FailureTimelineState(f));
        } else {
          emit(LoadedTimelineState(entries: append, groups: _groups, hasMore: true));
        }
      },
      (TimelinePage p) {
        _cursor = p.nextCursor;
        emit(
          LoadedTimelineState(
            entries: <TimelineEntry>[...append, ...p.entries],
            groups: _groups,
            hasMore: p.nextCursor != null,
          ),
        );
      },
    );
  }
}
