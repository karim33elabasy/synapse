import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/messaging/window_rules.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_three_pane.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/automation/domain/entities/message_template.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/entities/message_entity.dart';
import 'package:synapse/features/inbox/presentation/manager/inbox_list_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';
import 'package:synapse/features/inbox/presentation/widgets/blocking_questions.dart';
import 'package:synapse/features/inbox/presentation/widgets/composer.dart';
import 'package:synapse/features/inbox/presentation/widgets/manual_send_dialog.dart';
import 'package:synapse/features/inbox/presentation/widgets/media_tile.dart';
import 'package:synapse/features/inbox/presentation/widgets/message_list.dart';
import 'package:synapse/features/inbox/presentation/widgets/same_person_hint.dart';
import 'package:synapse/features/inbox/presentation/widgets/template_send_sheet.dart';
import 'package:synapse/features/inbox/presentation/widgets/thread_header.dart';

/// One open conversation: header and window strip, the bubbles, the blocking questions and the
/// reply box (or **Send by hand**).
class ThreadView extends StatelessWidget {
  const ThreadView({
    required this.layout,
    required this.canReply,
    required this.draft,
    required this.onDraft,
    this.onBack,
    this.onDetails,
    this.onOpenProfile,
    this.composerFocus,
    this.flows,
    this.aiStrip,
    this.teamPanel,
    this.savedReplies,
    this.manageReplies,
    this.attach,
    this.fillReply,
    this.linkSame,
    super.key,
  });

  final AppPaneLayout layout;
  final bool canReply;
  final String draft;
  final ValueChanged<String> onDraft;
  final VoidCallback? onBack;
  final VoidCallback? onDetails;
  final ValueChanged<String>? onOpenProfile;
  final FocusNode? composerFocus;

  /// The person's flow chips in the header (specs/017 T032); null hides them.
  final Widget Function(String contactId, String name)? flows;

  /// The AI agent's state with Take over / Give back (specs/028); null hides it.
  final Widget Function(String conversationId)? aiStrip;

  /// Assign, internal notes, people on this number (specs/028 round 2); null hides it.
  final Widget Function(String conversationId, ValueChanged<String>? openPerson)? teamPanel;

  /// Saved replies for `/` in the composer; null turns them off.
  final Future<List<SavedReply>> Function()? savedReplies;
  final void Function(BuildContext context)? manageReplies;

  /// Picks and sends a photo or PDF in the open conversation; null hides the paper-clip.
  final void Function(BuildContext context, String conversationId)? attach;

  /// "Same person?": joins this conversation's person with the other conversation's; null hides the hint.
  final void Function(BuildContext context, ConversationEntity current, ConversationEntity other)?
  linkSame;

  /// Fills {clinic}, {clinic_phone}, {next_appointment} of a saved reply from the server; null leaves them.
  final Future<String> Function(String conversationId, String body)? fillReply;

  void _toast(BuildContext context, Failure? f) {
    if (f == null || !context.mounted) {
      return;
    }
    final bool offline = f is NeedsInternetFailure;
    AppToast.show(
      context,
      message: offline ? InboxStrings.composerOffline.tr() : f.messageKey.tr(),
      tone: offline ? AppTone.info : AppTone.danger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThreadCubit cubit = context.read<ThreadCubit>();
    return BlocBuilder<ThreadCubit, ThreadState>(
      builder: (BuildContext context, ThreadState s) {
        final ConversationEntity? cv = s.conversation;
        if (!s.loaded) {
          return const AppSkeleton(rows: 5);
        }
        if (cv == null) {
          return AppEmptyState(
            icon: s.failure == null ? AppIcons.chat : AppIcons.error,
            title: s.failure == null
                ? InboxStrings.stateNoSelection.tr()
                : InboxStrings.stateError.tr(),
          );
        }
        final WindowState window = WindowRules.at(
          now: s.now,
          windowEndsAt: cv.windowEndsAt,
          freeEndsAt: cv.freeEndsAt,
        );
        final ComposerBlock block = s.block(canReply: canReply, windowOpen: window.canReply);
        final String? contactId = cv.contactId;
        final bool asked = cv.needsPerson || cv.pendingPhone != null;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            ThreadHeader(
              conversation: cv,
              window: window,
              onBack: layout == AppPaneLayout.one ? onBack : null,
              onDetails: layout == AppPaneLayout.three || contactId == null ? null : onDetails,
              onOpenProfile: contactId == null || onOpenProfile == null
                  ? null
                  : () => onOpenProfile!(contactId),
              flows: contactId == null || flows == null
                  ? null
                  : flows!(contactId, cv.name ?? cv.address),
            ),
            if (linkSame != null)
              SamePersonHint(
                key: ValueKey<String>('same_person_${cv.id}'),
                current: cv,
                others: context.watch<InboxListCubit>().state.conversations,
                onLink: (ConversationEntity other) => linkSame!(context, cv, other),
              ),
            Expanded(
              child: ColoredBox(
                color: context.colors.canvas,
                child: MessageList(
                  key: ValueKey<String>('thread_${cv.id}'),
                  messages: s.messages,
                  now: s.now,
                  senderName: cv.title,
                  online: s.online,
                  loadingEarlier: s.loadingEarlier,
                  earlierDone: s.earlierDone,
                  onLoadEarlier: () => unawaited(
                    cubit.loadEarlier().then((Failure? f) {
                      if (context.mounted) _toast(context, f);
                    }),
                  ),
                  windowOpen: window.canReply,
                  onSendTemplate: cubit.canUseTemplates && !cv.channel.isMeta
                      ? () => unawaited(
                          showTemplateSendSheet(context, cubit: cubit, kind: TemplateKind.template),
                        )
                      : null,
                  onSendAgain: (MessageEntity m) => unawaited(
                    cubit.sendAgain(m).then((Failure? f) {
                      if (context.mounted) _toast(context, f);
                    }),
                  ),
                  mediaBuilder: (MessageEntity m) => MediaTile(
                    key: ValueKey<String>('media_${m.id}'),
                    message: m,
                    now: s.now,
                    fetch: cubit.fetchMedia,
                    openExternally: cubit.openExternally,
                  ),
                ),
              ),
            ),
            if (asked)
              BlockingQuestions(
                conversation: cv,
                online: s.online,
                answerPhone: cubit.answerPhone,
                attach: cubit.attach,
                people: () async =>
                    (await cubit.actions.sharedPeople(params: cv.id))
                        .fold((_) => const <SharedPerson>[], (List<SharedPerson> p) => p),
              ),
            if (aiStrip != null) aiStrip!(cv.id),
            if (teamPanel != null) teamPanel!(cv.id, onOpenProfile),
            if (!BlockingQuestions.blocks(cv))
              Composer(
                key: ValueKey<String>('composer_${cv.id}'),
                block: block,
                online: s.online,
                draft: draft,
                onDraft: onDraft,
                focusNode: composerFocus,
                manualLeft: s.manualLeft,
                onSend: cubit.send,
                savedReplies: savedReplies,
                // {name}: the person's name as saved (or the chat name); {first_name}: its first word.
                fillVariables: (String body) async {
                  final String named = body
                      .replaceAll('{name}', cv.title)
                      .replaceAll('{first_name}', cv.title.split(' ').first);
                  return fillReply == null ? named : fillReply!(cv.id, named);
                },
                onAttach: attach == null ? null : () => attach!(context, cv.id),
                onManageReplies: manageReplies == null ? null : () => manageReplies!(context),
                // specs/017: an approved template when the window is closed; a conversation message with
                // buttons while it is open. Both need Automation's messages on this PC.
                onSendTemplate: cubit.canUseTemplates && !cv.channel.isMeta
                    ? () => unawaited(
                        showTemplateSendSheet(context, cubit: cubit, kind: TemplateKind.template),
                      )
                    : null,
                onConversationMessage: cubit.canUseTemplates
                    ? () => unawaited(
                        showTemplateSendSheet(context, cubit: cubit, kind: TemplateKind.session),
                      )
                    : null,
                onSendByHand: contactId == null || cv.channel.isMeta
                    ? null
                    : () => unawaited(() async {
                        final bool note = await cubit.takeManualNote();
                        if (!context.mounted) {
                          return;
                        }
                        await showManualSendDialog(
                          context,
                          text: draft,
                          left: s.manualLeft,
                          start: cubit.startManual,
                          finish: cubit.finishManual,
                          clinicNumberNote: note,
                        );
                      }()),
              ),
          ],
        );
      },
    );
  }
}
