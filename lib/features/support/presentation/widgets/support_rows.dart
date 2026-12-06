import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/support_strings.dart';
import 'package:synapse/core/support/domain/support_info.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// One phone, WhatsApp number or email: its label, the value (always left to right) and the
/// action ("Call", "Open WhatsApp", "Write") with "Copy" beside it.
class SupportContactRow extends StatelessWidget {
  const SupportContactRow({
    required this.contact,
    required this.icon,
    required this.actionLabel,
    required this.onAction,
    required this.onCopy,
    super.key,
  });

  final SupportContact contact;
  final IconData icon;
  final String actionLabel;
  final VoidCallback onAction;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      alignment: WrapAlignment.spaceBetween,
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s4,
      children: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (contact.label.isNotEmpty)
              Text(contact.label, style: t.caption.copyWith(color: c.textMuted)),
            // Numbers and addresses always read left to right, even inside Arabic text.
            Directionality(
              textDirection: ui.TextDirection.ltr,
              child: Text(contact.value, style: t.subtitle.copyWith(color: c.textPrimary)),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s8,
          children: <Widget>[
            AppButton(
              label: SupportStrings.copy.tr(),
              icon: AppIcons.copy,
              variant: AppButtonVariant.ghost,
              onPressed: onCopy,
            ),
            AppButton(
              label: actionLabel,
              icon: icon,
              variant: AppButtonVariant.secondary,
              onPressed: onAction,
            ),
          ],
        ),
      ],
    );
  }
}

/// The social links as buttons with the network's name, in a fixed order.
class SupportSocialLinks extends StatelessWidget {
  const SupportSocialLinks({required this.links, required this.onOpen, super.key});

  final Map<SupportNetwork, String> links;
  final ValueChanged<String> onOpen;

  static String nameOf(SupportNetwork n) => switch (n) {
    SupportNetwork.facebook => SupportStrings.networkFacebook.tr(),
    SupportNetwork.instagram => SupportStrings.networkInstagram.tr(),
    SupportNetwork.tiktok => SupportStrings.networkTiktok.tr(),
    SupportNetwork.youtube => SupportStrings.networkYoutube.tr(),
    SupportNetwork.linkedin => SupportStrings.networkLinkedin.tr(),
    SupportNetwork.x => SupportStrings.networkX.tr(),
    SupportNetwork.website => SupportStrings.networkWebsite.tr(),
  };

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        for (final SupportNetwork n in SupportNetwork.values)
          if (links[n] case final String url)
            Tooltip(
              message: url,
              child: AppButton(
                key: ValueKey<String>('support_social_${n.name}'),
                label: nameOf(n),
                icon: n == SupportNetwork.website ? AppIcons.globe : AppIcons.link,
                variant: AppButtonVariant.secondary,
                onPressed: () => onOpen(url),
              ),
            ),
      ],
    );
  }
}
