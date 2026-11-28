import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// "Lead" (عميل محتمل): someone who contacted the clinic on any channel and has no booking or visit
/// yet (`contacts.lifecycle = 'lead'`). The server makes them a patient at the first one, so the
/// chip simply goes away; patients carry no chip. Same look in the Inbox, search and the profile.
class AppLeadChip extends StatelessWidget {
  const AppLeadChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: CommonStrings.leadBadgeTip.tr(),
      child: AppStatusChip(
        key: const ValueKey<String>('lead_chip'),
        label: CommonStrings.leadBadge.tr(),
        tone: AppTone.info,
        icon: AppIcons.emptyPatients,
      ),
    );
  }
}
