import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/data/member_session_pool.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/config/app_config.dart';
import 'package:synapse/core/config/presentation/feature_gate.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/inbox_team_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';
import 'package:synapse/features/ai_agent/presentation/ai_state_strip.dart';
import 'package:synapse/features/ai_agent/presentation/comments_screen.dart';
import 'package:synapse/features/ai_agent/presentation/inbox_attach.dart';
import 'package:synapse/features/ai_agent/presentation/inbox_team_panel.dart';
import 'package:synapse/features/ai_agent/presentation/saved_replies_dialog.dart';
import 'package:synapse/features/automation/domain/usecases/flow_usecases.dart';
import 'package:synapse/features/automation/domain/usecases/template_usecases.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/domain/usecases/inbox_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/person_usecases.dart';
import 'package:synapse/features/inbox/domain/usecases/rating_usecases.dart';
import 'package:synapse/features/inbox/presentation/inbox_factory.dart';
import 'package:synapse/features/inbox/presentation/inbox_screen.dart';
import 'package:synapse/features/inbox/presentation/manager/inbox_list_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/person_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/rating_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_actions.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';
import 'package:synapse/features/inbox/presentation/widgets/rating_card.dart';
import 'package:synapse/features/patients/presentation/manager/journeys_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_flows_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/journeys_section.dart';
import 'package:synapse/features/patients/presentation/widgets/link_lead_dialog.dart';
import 'package:synapse/features/patients/presentation/widgets/person_flow_chips.dart';
import 'package:synapse/features/settings/domain/entities/messaging_rules.dart';
import 'package:synapse/features/shell/presentation/no_access_screen.dart';
import 'package:synapse/features/shell/presentation/not_found_screen.dart';

/// The Inbox (`/inbox`, `/inbox/:conversationId`, specs/016 US1), behind the `inbox` switch. Part of
/// the composition root: it reads `getIt`. [can] answers for the unlocked member (always true when
/// [lock] is false, in tests of single screens). [page] must give both paths the same page key, so
/// opening a conversation keeps the list (and its place) instead of building a new page.
List<RouteBase> inboxRoutes({
  required bool lock,
  required Page<void> Function(GoRouterState state, Widget child) page,
  required bool Function(BuildContext context, Permission p) can,
  required void Function(BuildContext context, InboxPerson person) book,
}) {
  bool allowed(BuildContext c) => !lock || can(c, Permission.inboxView);
  Page<void> build(BuildContext _, GoRouterState s) => reactivePage(page, s, (
    BuildContext c,
    Widget Function(GoRouterState, Widget) page,
  ) {
    if (!allowed(c)) {
      return page(s, denied(c, roles: const <RoleKey>[RoleKey.owner, RoleKey.receptionist]));
    }
    if (!getIt.isRegistered<WatchConversationsUsecase>()) {
      return page(s, const NotFoundScreen());
    }
    final String? id = s.pathParameters['conversationId'];
    final InboxFactory f = inboxFactory(
      canReply: !lock || can(c, Permission.inboxReply),
      // `tag_contact` takes `tags.manage` or `patients.edit` (the server's rule).
      canTag: !lock || can(c, Permission.tagsManage) || can(c, Permission.patientsEdit),
      canEditPerson: !lock || can(c, Permission.patientsEdit),
      canRegister: !lock || can(c, Permission.patientsCreate),
      canViewFlows: !lock || can(c, Permission.automationView),
      canStopFlows: !lock || can(c, Permission.automationManage) || can(c, Permission.patientsEdit),
      canRate: !lock || can(c, Permission.inboxView),
    );
    final bool canSettings = !lock || can(c, Permission.settingsClinic);
    final ValueListenable<AppConfig> config = getIt.isRegistered<AppConfigWatcher>()
        ? getIt<AppConfigWatcher>()
        : ValueNotifier<AppConfig>(const AppConfig());
    return page(
      s,
      FeatureGate(
        config: config,
        feature: AppConfig.inbox,
        child: _InboxHost(
          factory: f,
          conversationId: id,
          canSettings: canSettings,
          canReply: !lock || can(c, Permission.inboxReply),
          book: book,
        ),
      ),
    );
  });

  return <RouteBase>[
    GoRoute(path: AppRoutes.inbox, pageBuilder: build),
    GoRoute(path: AppRoutes.inboxConversation, pageBuilder: build),
  ];
}

/// The Inbox's cubit factory from the locator.
InboxFactory inboxFactory({
  required bool canReply,
  required bool canTag,
  required bool canEditPerson,
  bool canRegister = false,
  bool canViewFlows = false,
  bool canStopFlows = false,
  bool canRate = false,
}) {
  // Leads become patients through the patients' own sheet and link (specs/016 US2).
  final PatientsFactory patients = AppRouter.patientsFactory();
  final JourneysCubit Function()? journeys = patients.createJourneysCubit;
  final ClockService clock = getIt<ClockService>();
  final ThreadActions actions = ThreadActions(
    watchConversation: getIt(),
    watchThread: getIt(),
    watchOnline: getIt(),
    watchConnection: getIt(),
    watchManualLeft: getIt(),
    markRead: getIt(),
    sendReply: getIt(),
    resend: getIt(),
    loadEarlier: getIt(),
    openMedia: getIt(),
    openMediaExternally: getIt(),
    startManual: getIt(),
    openWhatsapp: getIt(),
    finishManual: getIt(),
    answerPendingPhone: getIt(),
    attach: getIt(),
    sharedPeople: getIt(),
    takeManualNote: getIt.isRegistered<TakeManualNoteUsecase>() ? getIt() : null,
    watchTemplates: getIt.isRegistered<WatchSendableTemplatesUsecase>() ? getIt() : null,
    templateValues: getIt.isRegistered<TemplateValuesUsecase>() ? getIt() : null,
    sendTemplate: getIt.isRegistered<SendTemplateUsecase>() ? getIt() : null,
  );
  return InboxFactory(
    canReply: canReply,
    canTag: canTag,
    canEditPerson: canEditPerson,
    discardMedia: getIt(),
    registerLead: canRegister
        ? (BuildContext c, InboxPerson p) => unawaited(
            registerLeadAsPatient(
              c,
              factory: patients,
              leadId: p.contactId,
              name: p.name,
              phone: p.phone,
            ),
          )
        : null,
    linkLead: canEditPerson && patients.createLinkLeadCubit != null
        ? (BuildContext c, InboxPerson p) =>
              unawaited(showLinkLeadDialog(c, factory: patients, leadId: p.contactId))
        : null,
    linkSame: canEditPerson && patients.createLinkLeadCubit != null
        ? (BuildContext c, ConversationEntity a, ConversationEntity b) {
            // A lead folds into a patient; two leads fold into the one that has a phone number (WhatsApp).
            final bool intoOther = !b.isLead || (a.isLead && b.channel == InboxChannel.whatsapp);
            final ConversationEntity from = intoOther ? a : b;
            final ConversationEntity into = intoOther ? b : a;
            unawaited(
              linkSamePerson(
                c,
                factory: patients,
                fromId: from.contactId!,
                intoId: into.contactId!,
                intoName: into.title,
              ),
            );
          }
        : null,
    journeys: journeys == null
        ? null
        : (String contactId) =>
              PersonJourneys(contactId: contactId, canEdit: canEditPerson, create: journeys),
    // specs/017 T032: "In: 72-hour race · step 3" with Stop, from the person's runs.
    flows: !getIt.isRegistered<WatchPersonFlowsUsecase>()
        ? null
        : (String contactId, String name) => PersonFlowChips(
            key: ValueKey<String>('inbox_flows_$contactId'),
            personName: name,
            create: () => PatientFlowsCubit(
              contactId: contactId,
              canView: canViewFlows,
              canEnter: false,
              canStop: canStopFlows,
              watchPersonFlowsUsecase: getIt(),
              watchOnlineUsecase: getIt(),
              activeFlowsUsecase: getIt(),
              enterFlowUsecase: getIt(),
              stopFlowRunUsecase: getIt(),
            ),
          ),
    // specs/028: the AI agent's state in the conversation, Take over / Give back (online only).
    aiStrip: !getIt.isRegistered<MemberSessionPool>()
        ? null
        : (String conversationId) => AiStateStrip(
            key: ValueKey<String>('inbox_ai_$conversationId'),
            conversationId: conversationId,
            remote: AiAgentRemote(pool: getIt(), identity: getIt()),
            canReply: canReply,
          ),
    // specs/028 round 2: assign, internal notes, people on this number, a typed phone to confirm (online only).
    teamPanel: !getIt.isRegistered<MemberSessionPool>()
        ? null
        : (String conversationId, ValueChanged<String>? openPerson) => InboxTeamPanel(
            key: ValueKey<String>('inbox_team_$conversationId'),
            conversationId: conversationId,
            remote: AiAgentRemote(pool: getIt(), identity: getIt()),
            canReply: canReply,
            onOpenPerson: openPerson,
          ),
    // Saved replies: `/` in the composer, and their list to add / edit / delete.
    savedReplies: !getIt.isRegistered<MemberSessionPool>()
        ? null
        : () async => (await AiAgentRemote(pool: getIt(), identity: getIt()).savedReplies())
              .map(
                (Map<String, dynamic> r) => (
                  shortcut: (r['shortcut'] as String?) ?? '',
                  title: (r['title'] as String?) ?? '',
                  body: (r['body'] as String?) ?? '',
                ),
              )
              .toList(),
    manageReplies: !getIt.isRegistered<MemberSessionPool>() || !canReply
        ? null
        : (BuildContext context) =>
              showSavedRepliesDialog(context, AiAgentRemote(pool: getIt(), identity: getIt())),
    fillReply: !getIt.isRegistered<MemberSessionPool>()
        ? null
        : (String conversationId, String body) async {
            final Map<String, dynamic> t = await AiAgentRemote(
              pool: getIt(),
              identity: getIt(),
            ).team(conversationId);
            final Object? v = t['vars'];
            final Map<String, dynamic> vars = v is Map<String, dynamic> ? v : <String, dynamic>{};
            String pick(String k) => (vars[k] as String?) ?? '';
            return body
                .replaceAll('{clinic}', pick('clinic'))
                .replaceAll('{clinic_phone}', pick('clinic_phone'))
                .replaceAll('{next_appointment}', pick('next_appointment'));
          },
    attach: !getIt.isRegistered<MemberSessionPool>() || !canReply
        ? null
        : (BuildContext context, String conversationId) => unawaited(
            pickAndSendAttachment(
              context,
              AiAgentRemote(pool: getIt(), identity: getIt()),
              conversationId,
            ),
          ),
    // specs/017 T049: the conversation's rating, Change and Rate now.
    rating: !getIt.isRegistered<WatchConversationRatingUsecase>()
        ? null
        : (String conversationId) => ConversationRatingCard(
            key: ValueKey<String>('inbox_rating_$conversationId'),
            canChange: canRate,
            create: () => RatingCubit(
              conversationId: conversationId,
              dailyLimit: MessagingRules.rateNowDaily,
              watchRatingUsecase: getIt(),
              watchServicesUsecase: getIt(),
              watchOnlineUsecase: getIt(),
              rateByHandUsecase: getIt(),
              markCheckedUsecase: getIt(),
              rateNowUsecase: getIt(),
            ),
          ),
    createList: () => InboxListCubit(
      clock: clock,
      watchConversationsUsecase: getIt(),
      nextInboxPageUsecase: getIt(),
      watchWaitingCountUsecase: getIt(),
      watchNotDeliveredCountUsecase: getIt(),
      watchOverdueRepliesUsecase: getIt(),
      watchInboxConnectionUsecase: getIt(),
      watchInboxOnlineUsecase: getIt(),
    ),
    createThread: (String id) => ThreadCubit(conversationId: id, clock: clock, actions: actions),
    createPerson: (String contactId) => PersonCubit(
      contactId: contactId,
      watchInboxPersonUsecase: getIt(),
      watchTagCatalogueUsecase: getIt(),
      tagPersonUsecase: getIt(),
      untagPersonUsecase: getIt(),
      setDoNotMessageUsecase: getIt(),
    ),
  );
}

/// Keeps one list cubit while the route moves between `/inbox` and `/inbox/<id>`.
class _InboxHost extends StatefulWidget {
  const _InboxHost({
    required this.factory,
    required this.conversationId,
    required this.canSettings,
    required this.canReply,
    required this.book,
  });

  final InboxFactory factory;
  final String? conversationId;
  final bool canSettings;
  final bool canReply;
  final void Function(BuildContext context, InboxPerson person) book;

  @override
  State<_InboxHost> createState() => _InboxHostState();
}

class _InboxHostState extends State<_InboxHost> {
  late final InboxListCubit _list = widget.factory.createList()..start();
  bool _showComments = false;
  CommentsCubit? _comments;

  @override
  void dispose() {
    _list.close();
    unawaited(_comments?.close());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool online = getIt.isRegistered<MemberSessionPool>();
    final Widget chats = BlocProvider<InboxListCubit>.value(
      value: _list,
      child: InboxScreen(
        factory: widget.factory,
        conversationId: widget.conversationId,
        onOpen: (String id) => context.go(AppRoutes.inboxOf(id)),
        onBackToList: () => context.go(AppRoutes.inbox),
        onOpenProfile: (String contactId) => context.go(AppRoutes.patient(contactId)),
        onBook: (InboxPerson p) => widget.book(context, p),
        onHowToConnect: widget.canSettings ? () => context.go(AppRoutes.messagesSettings) : null,
      ),
    );
    if (!online) {
      return chats;
    }
    // Chats and Facebook / Instagram comments in one place (specs/028 round 2): comments are read online.
    final CommentsCubit comments = _comments ??= CommentsCubit(
      remote: AiAgentRemote(pool: getIt(), identity: getIt()),
      canReply: widget.canReply,
      canEditRules: widget.canSettings,
    )..load();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s12),
          child: AppTabs<bool>(
            value: _showComments,
            onChanged: (bool v) => setState(() => _showComments = v),
            tabs: <AppTab<bool>>[
              AppTab<bool>(value: false, label: InboxTeamStrings.tabChats.tr()),
              AppTab<bool>(value: true, label: InboxTeamStrings.tabComments.tr()),
            ],
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _showComments ? 1 : 0,
            children: <Widget>[
              chats,
              BlocProvider<CommentsCubit>.value(value: comments, child: const CommentsScreen()),
            ],
          ),
        ),
      ],
    );
  }
}
