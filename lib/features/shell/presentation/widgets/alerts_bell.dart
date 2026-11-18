import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/alerts/domain/alert_entity.dart';
import 'package:synapse/core/alerts/manager/alerts_cubit.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/shell_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_value_text.dart';

/// The bell in the top bar: a count of unread alerts and a list that opens under it.
class AlertsBell extends StatelessWidget {
  const AlertsBell({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AlertsCubit cubit = context.watch<AlertsCubit>();
    final int unread = cubit.unread;
    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        AppIconButton(
          key: const ValueKey<String>('alerts_bell'),
          icon: AppIcons.bell,
          tooltip: ShellStrings.alertsTitle.tr(),
          onPressed: () => _open(context),
        ),
        if (unread > 0)
          PositionedDirectional(
            top: 2,
            end: 2,
            child: IgnorePointer(
              child: Container(
                key: const ValueKey<String>('alerts_badge'),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: c.danger, borderRadius: BorderRadius.circular(8)),
                child: Text(
                  '$unread',
                  style: context.type.caption.copyWith(color: c.onPrimary, fontSize: 10),
                ),
              ),
            ),
          ),
      ],
    );
  }

  void _open(BuildContext context) {
    final AlertsCubit cubit = context.read<AlertsCubit>();
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: AppColors.transparent,
      pageBuilder: (BuildContext dialogContext, _, _) {
        return BlocProvider<AlertsCubit>.value(value: cubit, child: const _AlertsPanel());
      },
    );
    cubit.markAllRead();
  }
}

class _AlertsPanel extends StatelessWidget {
  const _AlertsPanel();

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<AlertEntity> alerts = context.watch<AlertsCubit>().state;
    return Align(
      alignment: AlignmentDirectional.topEnd,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(top: AppSizes.topBarHeight, end: AppSizes.s24),
        child: Material(
          color: AppColors.transparent,
          child: Container(
            width: 380,
            constraints: const BoxConstraints(maxHeight: 420),
            padding: const EdgeInsets.all(AppSizes.s16),
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(AppSizes.r12),
              border: Border.all(color: c.border),
              boxShadow: AppShadows.level2(c),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  ShellStrings.alertsTitle.tr(),
                  style: context.type.subtitle.copyWith(color: c.textPrimary),
                ),
                const SizedBox(height: AppSizes.s12),
                if (alerts.isEmpty)
                  Text(
                    ShellStrings.alertsEmpty.tr(),
                    style: context.type.body.copyWith(color: c.textMuted),
                  )
                else
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: <Widget>[
                        for (final AlertEntity a in alerts)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  a.titleKey.tr(),
                                  style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                                ),
                                if (a.bodyKey != null)
                                  Text(
                                    a.bodyKey!.tr(),
                                    style: context.type.body.copyWith(color: c.textSecondary),
                                  ),
                                AppDateText(
                                  a.createdAt,
                                  withTime: true,
                                  style: context.type.caption.copyWith(color: c.textMuted),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                AppButton(
                  label: CommonStrings.close.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
