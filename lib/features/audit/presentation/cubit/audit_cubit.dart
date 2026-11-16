import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/audit/domain/audit_entry.dart';
import 'package:synapse/features/audit/domain/usecases/audit_usecases.dart';

enum AuditStatus { loading, ready, error }

class AuditState extends Equatable {
  const AuditState({
    this.status = AuditStatus.loading,
    this.entries = const <AuditEntry>[],
    this.filter = const AuditFilter(),
    this.members = const <({String id, String name})>[],
    this.failure,
  });

  final AuditStatus status;
  final List<AuditEntry> entries;
  final AuditFilter filter;
  final List<({String id, String name})> members;
  final Failure? failure;

  /// True when a full page came back, so there may be more.
  bool get mayHaveMore => entries.length >= filter.limit;

  AuditState copyWith({
    AuditStatus? status,
    List<AuditEntry>? entries,
    AuditFilter? filter,
    List<({String id, String name})>? members,
    Failure? Function()? failure,
  }) => AuditState(
    status: status ?? this.status,
    entries: entries ?? this.entries,
    filter: filter ?? this.filter,
    members: members ?? this.members,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[status, entries, filter, members, failure];
}

/// The change history, paged by 100, with the date, member and action filters.
class AuditCubit extends Cubit<AuditState> {
  AuditCubit({required this.watch, required this.members}) : super(const AuditState());

  final WatchAuditUsecase watch;
  final ListAuditMembersUsecase members;
  StreamSubscription<dynamic>? _sub;

  Future<void> start() async {
    unawaited(_loadMembers());
    _listen(state.filter);
  }

  Future<void> _loadMembers() async {
    try {
      final List<({String id, String name})> m = await members();
      if (!isClosed) {
        emit(state.copyWith(members: m));
      }
    } on Object {
      // The "Who" list stays empty; the log itself still loads.
    }
  }

  /// [paging] keeps the list on screen while more rows load ("Load more").
  void _listen(AuditFilter f, {bool paging = false}) {
    _sub?.cancel();
    emit(
      state.copyWith(
        status: paging ? state.status : AuditStatus.loading,
        filter: f,
        failure: () => null,
      ),
    );
    _sub = watch(params: f).listen(
      (Either<Failure, List<AuditEntry>> r) {
        if (isClosed) {
          return;
        }
        r.fold(
          (Failure x) => emit(state.copyWith(status: AuditStatus.error, failure: () => x)),
          (List<AuditEntry> v) =>
              emit(state.copyWith(status: AuditStatus.ready, entries: v, failure: () => null)),
        );
      },
      onError: (Object _) {
        if (!isClosed) {
          emit(
            state.copyWith(
              status: AuditStatus.error,
              failure: () => const StorageFailure(errorMessage: 'audit_stream'),
            ),
          );
        }
      },
    );
  }

  void setGroup(AuditGroup g) => _listen(state.filter.copyWith(group: g, limit: 100));

  void setMember(String? id) => _listen(state.filter.copyWith(memberId: () => id, limit: 100));

  void setRange(DateTime? from, DateTime? to) =>
      _listen(state.filter.copyWith(from: () => from, to: () => to, limit: 100));

  void loadMore() => _listen(state.filter.copyWith(limit: state.filter.limit + 100), paging: true);

  @override
  Future<void> close() {
    _sub?.cancel();
    return super.close();
  }
}
