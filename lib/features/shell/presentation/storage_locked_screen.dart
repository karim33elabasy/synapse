import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Shown instead of the app when the data on this device cannot be opened (its key is
/// missing or wrong). It shows no data and offers no way to reset: the file is never
/// recreated, so a clinic cannot lose its data by pressing a button.
class StorageLockedScreen extends StatelessWidget {
  const StorageLockedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colors.canvas,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
          child: AppEmptyState(
            icon: AppIcons.lock,
            title: ErrorStrings.storageLocked.tr(),
            body: ErrorStrings.storageLockedBody.tr(),
          ),
        ),
      ),
    );
  }
}
