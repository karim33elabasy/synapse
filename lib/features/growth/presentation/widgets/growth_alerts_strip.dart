import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/growth/domain/entities/growth_alert.dart';
import 'package:synapse/features/growth/presentation/manager/growth_alerts_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_alert_text.dart';

/// The alerts on the Growth dashboard (ui-contract "Alerts", FR-028): one warning banner each with its sentence, the
/// button to the right place and **Hide for 7 days** (asks nothing; undo in the toast). The PC's own findings carry
/// "checked on this PC" and cannot be hidden (they are not rows yet). Nothing when there is no alert.
class GrowthAlertsStrip extends StatelessWidget {
  const GrowthAlertsStrip({required this.currency, required this.onOpen, super.key});

  final String currency;
  final ValueChanged<String> onOpen;

  @override
  Widget build(BuildContext context) => BlocBuilder<GrowthAlertsCubit, GrowthAlertsState>(
    builder: (BuildContext context, GrowthAlertsState s) {
      if (s.alerts.isEmpty) {
        return const SizedBox.shrink();
      }
      final AppColors c = context.colors;
      return Column(
        key: const ValueKey<String>('growth_alerts'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            spacing: AppSizes.s4,
            children: <Widget>[
              Text(
                '${GrowthStrings.alertsTitle.tr()} (${s.alerts.length})',
                style: context.type.title,
              ),
              AppInfoTip(
                title: GrowthStrings.alertsTitle.tr(),
                body: GrowthStrings.alertsHelp.tr(),
              ),
            ],
          ),
          for (final GrowthAlert a in s.alerts)
            AppBanner(
              key: ValueKey<String>('growth_alert_${a.id}'),
              message: GrowthAlertText.sentence(a, currency),
              icon: AppIcons.warning,
              fg: c.warning,
              bg: c.warningSoft,
              action: Wrap(
                spacing: AppSizes.s8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  if (a.checkedHere) ...<Widget>[
                    AppStatusChip(label: GrowthStrings.checkedHere.tr(), tone: AppTone.info),
                    AppInfoTip(
                      title: GrowthStrings.checkedHere.tr(),
                      body: GrowthStrings.checkedHereHelp.tr(),
                    ),
                  ],
                  AppButton(
                    label: GrowthAlertText.action(a),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => onOpen(GrowthAlertText.route(a)),
                  ),
                  if (!a.checkedHere)
                    AppButton(
                      key: ValueKey<String>('growth_alert_hide_${a.id}'),
                      label: GrowthStrings.alertHide.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => _hide(context, a),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );

  Future<void> _hide(BuildContext context, GrowthAlert a) async {
    final GrowthAlertsCubit cubit = context.read<GrowthAlertsCubit>();
    if (!await cubit.hide(a) || !context.mounted) {
      return;
    }
    AppToast.show(
      context,
      message: GrowthStrings.alertHidden.tr(),
      actionLabel: GrowthStrings.alertUndo.tr(),
      onAction: () => cubit.hide(a, hide: false),
    );
  }
}
