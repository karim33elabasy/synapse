import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/settings/domain/entities/storage_usage.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_cubits.dart';

/// Settings > Clinic: how much of the clinic's one storage space is used (website pictures, bill photos, brand
/// files, other), with a warning from 80% and a plain "full" state (spec 025). Read from the server, so it shows a
/// sentence and "Try again" instead of a number when this PC cannot reach it.
class StorageMeterCard extends StatelessWidget {
  const StorageMeterCard({super.key});

  static const int _megabyte = 1024 * 1024;

  /// "12.5 MB" in the app's language; one decimal only when it matters.
  static String megabytes(BuildContext context, int bytes) {
    final NumberFormat f = NumberFormat('#,##0.#', context.locale.toLanguageTag());
    return SettingsStrings.storageMb.tr(args: <String>[f.format(bytes / _megabyte)]);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    // Without the reader (a screen test that does not need it) there is nothing to show.
    try {
      context.read<StorageUsageCubit>();
    } on ProviderNotFoundException {
      return const SizedBox.shrink();
    }
    return BlocBuilder<StorageUsageCubit, StorageUsageState>(
      builder: (BuildContext context, StorageUsageState state) {
        return AppSection(
          key: const ValueKey<String>('storage_meter'),
          title: SettingsStrings.storageTitle.tr(),
          description: SettingsStrings.storageHelp.tr(),
          icon: AppIcons.saved,
          child: switch (state) {
            StorageUsageLoading() => const AppSkeleton(rows: 1),
            StorageUsageFailed() => Row(
              spacing: AppSizes.s12,
              children: <Widget>[
                Expanded(
                  child: Text(
                    SettingsStrings.storageFailed.tr(),
                    key: const ValueKey<String>('storage_failed'),
                    style: context.type.body.copyWith(color: c.textSecondary),
                  ),
                ),
                AppButton(
                  key: const ValueKey<String>('storage_retry'),
                  label: SettingsStrings.storageRetry.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: context.read<StorageUsageCubit>().load,
                ),
              ],
            ),
            StorageUsageLoaded(:final StorageUsage usage) => _Loaded(usage: usage),
          },
        );
      },
    );
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({required this.usage});

  final StorageUsage usage;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final StorageLevel level = usage.level;
    final Color tone = switch (level) {
      StorageLevel.ok => c.primary,
      StorageLevel.warning => c.warning,
      StorageLevel.full => c.danger,
    };
    final String? notice = switch (level) {
      StorageLevel.ok => null,
      StorageLevel.warning => SettingsStrings.storageWarn.tr(args: <String>['${usage.percent}']),
      StorageLevel.full => SettingsStrings.storageFull.tr(),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Text(
          SettingsStrings.storageOf.tr(
            args: <String>[
              StorageMeterCard.megabytes(context, usage.total),
              StorageMeterCard.megabytes(context, usage.limit),
            ],
          ),
          key: const ValueKey<String>('storage_total'),
          style: context.type.title.copyWith(color: c.textPrimary),
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSizes.rMd),
          child: LinearProgressIndicator(
            key: const ValueKey<String>('storage_bar'),
            value: usage.share,
            minHeight: 8,
            color: tone,
            backgroundColor: c.surfaceSunken,
            semanticsLabel: SettingsStrings.storageTitle.tr(),
          ),
        ),
        if (notice != null)
          AppBanner(
            key: ValueKey<String>('storage_${level.name}'),
            message: notice,
            icon: AppIcons.warning,
            fg: tone,
            bg: level == StorageLevel.full ? c.dangerSoft : c.warningSoft,
          ),
        for (final (String, int) row in <(String, int)>[
          (SettingsStrings.storageSiteMedia, usage.siteMedia),
          (SettingsStrings.storageBillPhotos, usage.billPhotos),
          (SettingsStrings.storagePatientFiles, usage.patientFiles),
          (SettingsStrings.storageBrand, usage.brand),
          (SettingsStrings.storageOther, usage.other),
        ])
          Row(
            children: <Widget>[
              Expanded(
                child: Text(row.$1.tr(), style: context.type.body.copyWith(color: c.textSecondary)),
              ),
              Text(
                StorageMeterCard.megabytes(context, row.$2),
                style: context.type.body.copyWith(color: c.textPrimary),
              ),
            ],
          ),
      ],
    );
  }
}
