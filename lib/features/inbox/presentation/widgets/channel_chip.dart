import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';

/// Where a conversation happens, shown only for Messenger and Instagram (WhatsApp is the default).
class ChannelChip extends StatelessWidget {
  const ChannelChip(this.channel, {super.key});

  final InboxChannel channel;

  static String? label(InboxChannel c) => switch (c) {
    InboxChannel.whatsapp => null,
    InboxChannel.messenger => InboxStrings.channelMessenger.tr(),
    InboxChannel.instagram => InboxStrings.channelInstagram.tr(),
  };

  @override
  Widget build(BuildContext context) {
    final String? text = label(channel);
    if (text == null) {
      return const SizedBox.shrink();
    }
    return AppStatusChip(
      key: ValueKey<String>('channel_${channel.value}'),
      label: text,
      icon: AppIcons.chat,
    );
  }
}
