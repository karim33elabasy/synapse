import 'package:equatable/equatable.dart';

/// What the top bar says about sync. The order of the states is the order of their priority:
/// a refused change matters more than being offline, which matters more than a queue.
enum SyncState { needsAttention, offline, waiting, upToDate }

class SyncStatusEntity extends Equatable {
  const SyncStatusEntity({
    required this.state,
    this.waitingCount = 0,
    this.issueCount = 0,
    this.lastContactAt,
    this.firstDownload = false,
  });

  /// The one status shown (specs/002 data-model.md "Sync status"):
  /// needs attention (open issues) → offline (not connected) → waiting (queued changes) →
  /// up to date.
  factory SyncStatusEntity.resolve({
    required bool connected,
    required int queued,
    required int openIssues,
    DateTime? lastContactAt,
    bool firstDownload = false,
  }) {
    final SyncState state = openIssues > 0
        ? SyncState.needsAttention
        : (!connected ? SyncState.offline : (queued > 0 ? SyncState.waiting : SyncState.upToDate));
    return SyncStatusEntity(
      state: state,
      waitingCount: queued,
      issueCount: openIssues,
      lastContactAt: lastContactAt,
      firstDownload: firstDownload,
    );
  }

  final SyncState state;

  /// Changes made on this PC that have not reached the clinic yet.
  final int waitingCount;
  final int issueCount;

  /// The last time this PC was in touch with the clinic's server.
  final DateTime? lastContactAt;

  /// Connected, but the clinic's data has not finished arriving on this PC yet (a new PC).
  final bool firstDownload;

  @override
  List<Object?> get props => <Object?>[
    state,
    waitingCount,
    issueCount,
    lastContactAt,
    firstDownload,
  ];
}
