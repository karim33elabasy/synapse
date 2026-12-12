import 'dart:async';
import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/files/image_compress.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';

/// The clinic logo on receipts: whether one is saved, and "Choose logo" (online; PNG or JPEG under
/// 512 KB, checked from the file's own bytes). A bad file keeps the old logo.
class IdentityLogoRow extends StatelessWidget {
  const IdentityLogoRow({required this.hasLogo, required this.online, super.key});

  final bool hasLogo;
  final bool online;

  Future<void> _choose(BuildContext context) async {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final XFile? file = await openFile(
      acceptedTypeGroups: const <XTypeGroup>[
        XTypeGroup(label: 'images', extensions: <String>['png', 'jpg', 'jpeg', 'webp']),
      ],
    );
    if (file == null) {
      return;
    }
    // Any size is taken: the picture is made small here (512 px, no metadata) before it is uploaded.
    final CompressResult r = await ImageCompress.run(
      await file.readAsBytes(),
      profile: CompressProfile.logo,
    );
    if (!context.mounted) {
      return;
    }
    final Uint8List? bytes = r.bytes;
    if (bytes == null) {
      AppToast.show(context, message: CashStrings.logoTooBig.tr(), tone: AppTone.danger);
      return;
    }
    await cubit.uploadLogo(bytes, r.extension);
  }

  @override
  Widget build(BuildContext context) {
    if (context.read<MoneySettingsCubit?>() == null) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    return Row(
      spacing: AppSizes.s12,
      children: <Widget>[
        Icon(
          hasLogo ? AppIcons.checkCircle : AppIcons.info,
          size: AppSizes.iconDesktop,
          color: hasLogo ? c.success : c.textMuted,
        ),
        Expanded(
          child: Text(
            (hasLogo ? SetupStrings.identityLogoSaved : SetupStrings.identityLogoNone).tr(),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
        ),
        AppButton(
          key: const ValueKey<String>('setup_identity_logo'),
          label: (hasLogo ? SetupStrings.identityLogoChange : SetupStrings.identityLogoChoose).tr(),
          variant: AppButtonVariant.secondary,
          onPressed: online ? () => unawaited(_choose(context)) : null,
        ),
      ],
    );
  }
}
