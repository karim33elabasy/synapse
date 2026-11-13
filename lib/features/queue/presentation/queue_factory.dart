import 'package:synapse/features/queue/presentation/manager/walk_in_cubit.dart';

/// What the queue screens need from the route.
class QueueFactory {
  const QueueFactory({required this.createWalkInCubit, this.canManage = true});

  final WalkInCubit Function() createWalkInCubit;

  /// The member may run the queue (`queue.manage`).
  final bool canManage;
}
