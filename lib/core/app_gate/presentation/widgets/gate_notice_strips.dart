import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/app_gate/domain/entities/gate_state.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_cubit.dart';
import 'package:synapse/core/strings/app_gate_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// The gate's notices under the top bar of every screen: a minimum announced for later (stays), a newer version
/// (dismissed per version for the day) and the offline countdown from 7 days (dismissed for the day). The last 3
/// days and the lock itself are shown by `AppGateLayer` above everything.
class GateNoticeStrips extends StatelessWidget {
  const GateNoticeStrips({super.key});

  @override
  Widget build(BuildContext context) {
    AppGateCubit? cubit;
    try {
      cubit = context.read<AppGateCubit>();
    } on Object {
      cubit = null;
    }
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<AppGateCubit, GateView>(
      bloc: cubit,
      builder: (BuildContext context, GateView v) {
        final GateState g = v.gate;
        if (!v.ready || g.locked) {
          return const SizedBox.shrink();
        }
        final String lang = context.locale.languageCode;
        final AppGateCubit c = cubit!;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (g.upcomingMin != null && g.upcomingAt != null)
              AppAlertStrip(
                key: const ValueKey<String>('gate_upcoming'),
                tone: AppAlertTone.warning,
                message: AppGateStrings.noticeUpcoming.tr(
                  args: <String>[
                    AppFormat.dateTime(g.upcomingAt!, lang),
                    g.version,
                    g.upcomingMin!,
                  ],
                ),
                actionLabel: AppGateStrings.update.tr(),
                onAction: c.startUpdate,
              ),
            if (g.showUpdateNotice && g.upcomingMin == null)
              AppAlertStrip(
                key: const ValueKey<String>('gate_update'),
                icon: AppIcons.download,
                message: AppGateStrings.noticeUpdate.tr(
                  args: <String>[g.lease?.latestVersion ?? '', g.version],
                ),
                actionLabel: AppGateStrings.update.tr(),
                onAction: c.startUpdate,
                dismissLabel: AppGateStrings.later.tr(),
                onDismiss: c.dismissUpdate,
              ),
            if (g.showOfflineNotice)
              AppAlertStrip(
                key: const ValueKey<String>('gate_offline'),
                tone: AppAlertTone.warning,
                icon: AppIcons.syncOffline,
                message: AppGateStrings.noticeOffline.counted(g.daysLeft ?? 0),
                actionLabel: (v.checking ? AppGateStrings.checking : AppGateStrings.tryConnect)
                    .tr(),
                onAction: v.checking ? null : c.tryConnect,
                dismissLabel: AppGateStrings.later.tr(),
                onDismiss: c.dismissOffline,
              ),
          ],
        );
      },
    );
  }
}
