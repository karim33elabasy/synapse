import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/patients/presentation/manager/patient_messages_cubit.dart';

/// "Messages" on the profile (specs/016): the last three WhatsApp messages and **Open
/// conversation**. Shows nothing when the route gives no [PatientMessagesCubit] (the member does
/// not see the Inbox).
class PatientMessagesSection extends StatelessWidget {
  const PatientMessagesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final PatientMessagesCubit? cubit = _cubit(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = Localizations.localeOf(context).languageCode;
    return BlocBuilder<PatientMessagesCubit, PatientMessagesState>(
      bloc: cubit,
      builder: (BuildContext context, PatientMessagesState s) {
        final String? id = s.conversationId;
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: AppSection(
            title: InboxStrings.personMessages.tr(),
            icon: AppIcons.chat,
            action: id == null
                ? null
                : AppButton(
                    key: const ValueKey<String>('profile_open_conversation'),
                    label: InboxStrings.personOpenConversation.tr(),
                    variant: AppButtonVariant.soft,
                    onPressed: () => context.go(AppRoutes.inboxOf(id)),
                  ),
            child: s.messages.isEmpty
                ? Text(
                    InboxStrings.personNoMessages.tr(),
                    style: t.caption.copyWith(color: c.textMuted),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      for (final MessageEntity m in s.messages)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: AppSizes.s8,
                          children: <Widget>[
                            Expanded(
                              child: Text(
                                m.ours ? InboxStrings.listOurs.tr(args: <String>[m.body]) : m.body,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: t.body.copyWith(
                                  color: m.ours ? c.textSecondary : c.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              AppFormat.dateTime(m.occurredAt, lang),
                              style: t.caption.copyWith(color: c.textMuted),
                            ),
                          ],
                        ),
                    ],
                  ),
          ),
        );
      },
    );
  }

  static PatientMessagesCubit? _cubit(BuildContext context) {
    try {
      return BlocProvider.of<PatientMessagesCubit>(context);
    } on Object {
      return null;
    }
  }
}
