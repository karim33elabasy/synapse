import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/data/idle_lock_repo_impl.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// "This PC": its own auto-lock time, on top of the clinic's. The reception desk locks sooner than the
/// back office. Saved on this PC only (never synced); "Same as the clinic" removes it.
class IdleDeviceCard extends StatelessWidget {
  const IdleDeviceCard({required this.clinicMinutes, super.key});

  /// The clinic-wide value, shown as what "Same as the clinic" means.
  final int clinicMinutes;

  /// The quick choices of a PC; the first is the reception-desk preset.
  static const List<int> presets = <int>[3, 5, 10, 15, 30];

  /// The minutes of the reception-desk preset.
  static const int receptionMinutes = 3;

  @override
  Widget build(BuildContext context) {
    if (!getIt.isRegistered<AppDatabase>()) {
      return const SizedBox.shrink();
    }
    final LocalDeviceSettingsDatasource store = LocalDeviceSettingsDatasource(db: getIt());
    final AppColors c = context.colors;
    return StreamBuilder<String?>(
      stream: store.watchValue(IdleLockRepoImpl.deviceKey),
      builder: (BuildContext context, AsyncSnapshot<String?> snap) {
        final int? own = IdleLockRepoImpl.parseDevice(snap.data);
        return AppCard(
          key: const ValueKey<String>('idle_device_card'),
          padding: const EdgeInsets.all(AppSizes.s24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(AppIcons.pc, size: AppSizes.iconDesktop, color: c.primary),
                  const SizedBox(width: AppSizes.s12),
                  Expanded(
                    child: Text(
                      SettingsStrings.idleDeviceTitle.tr(),
                      style: context.type.title.copyWith(color: c.textPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSizes.s8),
              Text(
                SettingsStrings.idleDeviceHelp.tr(),
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
              const SizedBox(height: AppSizes.s16),
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  AppChip(
                    key: const ValueKey<String>('idle_device_follow'),
                    label: SettingsStrings.idleDeviceFollow.tr(args: <String>['$clinicMinutes']),
                    selected: own == null,
                    onPressed: () => store.clearValue(IdleLockRepoImpl.deviceKey),
                  ),
                  for (final int m in presets)
                    AppChip(
                      key: ValueKey<String>('idle_device_$m'),
                      label: m == receptionMinutes
                          ? SettingsStrings.idleDeviceReception.tr(args: <String>['$m'])
                          : SettingsStrings.idlePreset.tr(args: <String>['$m']),
                      selected: own == m,
                      onPressed: () => store.writeValue(IdleLockRepoImpl.deviceKey, '$m'),
                    ),
                ],
              ),
              const SizedBox(height: AppSizes.s12),
              Text(
                own == null
                    ? SettingsStrings.idleDeviceNowClinic.counted(clinicMinutes)
                    : SettingsStrings.idleDeviceNowOwn.counted(own),
                key: const ValueKey<String>('idle_device_now'),
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            ],
          ),
        );
      },
    );
  }
}
