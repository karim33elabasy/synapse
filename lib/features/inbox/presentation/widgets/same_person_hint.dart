import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/presentation/widgets/channel_chip.dart';
import 'package:synapse/features/patients/domain/rules/name_similarity.dart';

/// A quiet "Same person?" line above a thread when another conversation (another channel or number) carries the
/// same name (QA round F10): "Karim Adel also wrote on Messenger. Same person?" with **Link** and a dismiss.
/// Linking uses the existing person-link flow; nothing happens until reception answers.
class SamePersonHint extends StatefulWidget {
  const SamePersonHint({
    required this.current,
    required this.others,
    required this.onLink,
    super.key,
  });

  final ConversationEntity current;
  final List<ConversationEntity> others;
  final void Function(ConversationEntity other) onLink;

  /// The conversation that looks like [current]'s person, or null. Both people must be known by a full name; two
  /// patients are never offered (that is a merge, not a link); a lead and a patient, or two leads, are.
  static ConversationEntity? candidate(
    ConversationEntity current,
    Iterable<ConversationEntity> others,
  ) {
    final String? name = current.name;
    if (current.contactId == null || name == null || NameSimilarity.tokens(name).length < 2) {
      return null;
    }
    for (final ConversationEntity o in others) {
      final String? other = o.name;
      if (o.id == current.id ||
          o.contactId == null ||
          o.contactId == current.contactId ||
          other == null ||
          (!o.isLead && !current.isLead)) {
        continue;
      }
      if (NameSimilarity.likely(name, other)) {
        return o;
      }
    }
    return null;
  }

  @override
  State<SamePersonHint> createState() => _SamePersonHintState();
}

class _SamePersonHintState extends State<SamePersonHint> {
  final Set<String> _dismissed = <String>{};

  static String _channel(InboxChannel c) =>
      ChannelChip.label(c) ?? InboxStrings.channelWhatsapp.tr();

  @override
  Widget build(BuildContext context) {
    final ConversationEntity? other = SamePersonHint.candidate(widget.current, widget.others);
    if (other == null || _dismissed.contains('${widget.current.id}|${other.id}')) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    return Container(
      key: const ValueKey<String>('same_person_hint'),
      color: c.infoSoft,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s16,
        vertical: AppSizes.s8,
      ),
      child: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          Expanded(
            child: Text(
              InboxStrings.personSameHint.tr(args: <String>[other.title, _channel(other.channel)]),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          ),
          AppButton(
            key: const ValueKey<String>('same_person_link'),
            label: InboxStrings.personLinkAction.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => widget.onLink(other),
          ),
          AppButton(
            key: const ValueKey<String>('same_person_dismiss'),
            label: InboxStrings.personSameNo.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => setState(() => _dismissed.add('${widget.current.id}|${other.id}')),
          ),
        ],
      ),
    );
  }
}
