import 'dart:async';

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
import 'package:synapse/features/inbox/presentation/widgets/manual_send_dialog.dart';
import 'package:synapse/features/patients/presentation/manager/patient_messages_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_reach.dart';

/// "Messages" on the profile (specs/016): the last three WhatsApp messages, **Open
/// conversation** and **Send by hand** (T048, for who may reply). Shows nothing when the route
/// gives no [PatientMessagesCubit] (the member does not see the Inbox).
class PatientMessagesSection extends StatelessWidget {
  const PatientMessagesSection({this.phone = '', super.key});

  /// The person's phone (E.164): where a message sent by hand goes.
  final String phone;

  Future<void> _sendByHand(BuildContext context, PatientMessagesCubit cubit, int left) async {
    final bool note = await cubit.takeManualNote();
    if (!context.mounted) {
      return;
    }
    await showManualSendDialog(
      context,
      text: '',
      left: left,
      start: (String text) => cubit.startManual(text, phone: phone),
      finish: cubit.finishManual,
      clinicNumberNote: note,
    );
  }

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
        final bool dnm = maybePatientReach(context)?.state.person?.doNotMessage ?? false;
        // Why "Send by hand" cannot be used now (asked for no messages, today's limit used up).
        final String? blocked = dnm
            ? InboxStrings.composerDoNotMessage.tr()
            : (s.loaded && s.manualLeft <= 0 ? InboxStrings.manualLimitReached.tr() : null);
        return Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
          child: AppSection(
            title: InboxStrings.personMessages.tr(),
            icon: AppIcons.chat,
            action: id == null && !cubit.canSendByHand
                ? null
                : Wrap(
                    spacing: AppSizes.s8,
                    runSpacing: AppSizes.s8,
                    children: <Widget>[
                      if (cubit.canSendByHand)
                        AppButton(
                          key: const ValueKey<String>('profile_send_by_hand'),
                          label: InboxStrings.manualButton.tr(),
                          icon: AppIcons.send,
                          variant: AppButtonVariant.secondary,
                          onPressed: blocked != null || phone.isEmpty
                              ? null
                              : () => unawaited(_sendByHand(context, cubit, s.manualLeft)),
                          disabledReason: blocked ?? InboxStrings.manualNeedsPerson.tr(),
                        ),
                      if (id != null)
                        AppButton(
                          key: const ValueKey<String>('profile_open_conversation'),
                          label: InboxStrings.personOpenConversation.tr(),
                          variant: AppButtonVariant.soft,
                          onPressed: () => context.go(AppRoutes.inboxOf(id)),
                        ),
                    ],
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
