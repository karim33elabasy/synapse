import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/sync/domain/entities/sync_status_entity.dart';
import 'package:synapse/core/sync/manager/sync_status_cubit.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';

/// Builds with whether this PC is in touch with the clinic's server. Screens with online-only
/// actions use it to disable them and show one hint. Without sync status (plain tests) the PC
/// counts as online.
class OnlineScope extends StatelessWidget {
  const OnlineScope({required this.builder, super.key});

  final Widget Function(BuildContext context, bool online) builder;

  @override
  Widget build(BuildContext context) {
    SyncStatusCubit? cubit;
    try {
      cubit = context.read<SyncStatusCubit>();
    } on ProviderNotFoundException {
      return builder(context, true);
    }
    return BlocBuilder<SyncStatusCubit, StreamState<SyncStatusEntity>>(
      bloc: cubit,
      builder: (BuildContext context, StreamState<SyncStatusEntity> state) {
        final bool offline =
            state is SuccessStreamState<SyncStatusEntity> && state.data.state == SyncState.offline;
        return builder(context, !offline);
      },
    );
  }
}
