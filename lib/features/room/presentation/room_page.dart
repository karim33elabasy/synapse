import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/room_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/room/domain/room_view.dart';
import 'package:synapse/features/room/presentation/manager/room_cubit.dart';

/// The doctor's room screen: large type, one big button. No booking, no money, no other doctors.
class RoomPage extends StatelessWidget {
  const RoomPage({this.linked = true, super.key});

  /// `false` when the signed-in member has no linked doctor.
  final bool linked;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    if (!linked) {
      return Scaffold(
        backgroundColor: c.canvas,
        body: AppEmptyState(icon: Icons.link_off, title: RoomStrings.roomNotLinked.tr()),
      );
    }
    return Scaffold(
      backgroundColor: c.canvas,
      body: BlocConsumer<RoomCubit, RoomState>(
        listenWhen: (RoomState a, RoomState b) => a.sentSeq != b.sentSeq,
        listener: (BuildContext context, RoomState s) =>
            AppToast.show(context, message: RoomStrings.roomReadySent.tr()),
        builder: (BuildContext context, RoomState s) {
          final RoomView? v = s.view;
          if (v == null) {
            return const Center(child: CircularProgressIndicator());
          }
          return Padding(
            padding: const EdgeInsetsDirectional.all(AppSizes.s24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  RoomStrings.roomTitle.tr(),
                  style: context.type.headline.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: AppSizes.s16),
                _Current(patient: v.current),
                const SizedBox(height: AppSizes.s24),
                if (v.next.isNotEmpty) ...<Widget>[
                  Text(
                    RoomStrings.roomNextThree.tr(),
                    style: context.type.title.copyWith(color: c.textSecondary),
                  ),
                  const SizedBox(height: AppSizes.s8),
                  for (final RoomPatient p in v.next)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                      child: Text(
                        p.name,
                        style: context.type.headline.copyWith(color: c.textPrimary),
                      ),
                    ),
                ],
                const Spacer(),
                AppButton(
                  key: const ValueKey<String>('room_ready'),
                  label: RoomStrings.roomReadyForNext.tr(),
                  size: AppButtonSize.lg,
                  expand: true,
                  isLoading: s.sending,
                  onPressed: v.ready == RoomReadyState.ready || s.sending
                      ? null
                      : () => context.read<RoomCubit>().ready(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Current extends StatelessWidget {
  const _Current({required this.patient});

  final RoomPatient? patient;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final RoomPatient? p = patient;
    if (p == null) {
      return Text(
        RoomStrings.roomNoPatient.tr(),
        style: context.type.display.copyWith(color: c.textSecondary),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          RoomStrings.roomCurrent.tr(),
          style: context.type.title.copyWith(color: c.textSecondary),
        ),
        Text(
          p.name,
          key: const ValueKey<String>('room_current'),
          style: context.type.display.copyWith(color: c.textPrimary),
        ),
        if (p.alertKinds.isNotEmpty)
          Text(
            '${RoomStrings.roomAlerts.tr()}: ${p.alertKinds.map((k) => k.value).join(', ')}',
            style: context.type.subtitle.copyWith(color: c.textSecondary),
          ),
      ],
    );
  }
}
