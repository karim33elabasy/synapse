import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_three_pane.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_person.dart';
import 'package:synapse/features/inbox/presentation/inbox_factory.dart';
import 'package:synapse/features/inbox/presentation/manager/inbox_list_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/person_cubit.dart';
import 'package:synapse/features/inbox/presentation/manager/thread_cubit.dart';
import 'package:synapse/features/inbox/presentation/widgets/conversation_list.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_filter_sheet.dart';
import 'package:synapse/features/inbox/presentation/widgets/person_pane.dart';
import 'package:synapse/features/inbox/presentation/widgets/thread_view.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';

/// The Inbox (`/inbox`, `/inbox/:conversationId`, specs/016 US1): list · thread · person on the
/// three-pane layout, folding to two and one pane by width. Reading works offline; sending needs
/// the internet. The list cubit comes from the route; the open conversation's cubits are made here.
class InboxScreen extends StatefulWidget {
  const InboxScreen({
    required this.factory,
    required this.onOpen,
    required this.onBackToList,
    this.conversationId,
    this.onOpenProfile,
    this.onBook,
    this.onHowToConnect,
    super.key,
  });

  final InboxFactory factory;
  final String? conversationId;
  final ValueChanged<String> onOpen;
  final VoidCallback onBackToList;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<InboxPerson>? onBook;
  final VoidCallback? onHowToConnect;

  @override
  State<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends State<InboxScreen> {
  /// Unsent text per conversation, kept while the Inbox is open.
  final Map<String, String> _drafts = <String, String>{};
  final FocusNode _listFocus = FocusNode(debugLabel: 'inbox_list');
  final FocusNode _composerFocus = FocusNode(debugLabel: 'inbox_composer');
  final FocusNode _searchFocus = FocusNode(debugLabel: 'inbox_search');
  bool _personOpen = false;

  @override
  void didUpdateWidget(InboxScreen old) {
    super.didUpdateWidget(old);
    if (old.conversationId != widget.conversationId) {
      _personOpen = false;
    }
  }

  @override
  void dispose() {
    unawaited(widget.factory.discardMedia?.call(params: const NoParams()));
    _listFocus.dispose();
    _composerFocus.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Ctrl+↑ / Ctrl+↓: the previous or next conversation of the list.
  void _step(int by) {
    final List<ConversationEntity> rows = context.read<InboxListCubit>().state.conversations;
    if (rows.isEmpty) {
      return;
    }
    final int at = rows.indexWhere((ConversationEntity c) => c.id == widget.conversationId);
    widget.onOpen(rows[(at + by).clamp(0, rows.length - 1)].id);
  }

  Future<void> _filters() async {
    final InboxListCubit list = context.read<InboxListCubit>();
    final PersonCubit? person = _personCubit;
    final InboxFilter? f = await showInboxFilterSheet(
      context,
      filter: list.state.filter,
      tags: person?.state.choices ?? const <TagEntity>[],
    );
    if (f != null) {
      list.setFilter(f);
    }
  }

  PersonCubit? _personCubit;

  @override
  Widget build(BuildContext context) {
    final String? id = widget.conversationId;
    final Widget body = _Panes(
      conversationId: id,
      factory: widget.factory,
      drafts: _drafts,
      personOpen: _personOpen,
      listFocus: _listFocus,
      composerFocus: _composerFocus,
      searchFocus: _searchFocus,
      onOpen: widget.onOpen,
      onBackToList: widget.onBackToList,
      onTogglePerson: () => setState(() => _personOpen = !_personOpen),
      onClosePerson: () => setState(() => _personOpen = false),
      onFilters: () => unawaited(_filters()),
      onOpenProfile: widget.onOpenProfile,
      onBook: widget.onBook,
      onHowToConnect: widget.onHowToConnect,
      onPersonCubit: (PersonCubit? c) => _personCubit = c,
    );
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowUp, control: true): () => _step(-1),
        const SingleActivator(LogicalKeyboardKey.arrowDown, control: true): () => _step(1),
        // Ctrl+K: jump to the search box to find a conversation by name, number or word.
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): _searchFocus.requestFocus,
        const SingleActivator(LogicalKeyboardKey.keyT, control: true): () {
          final PersonCubit? p = _personCubit;
          if (p != null && widget.factory.canTag) {
            unawaited(showPersonTagPicker(context, p));
          }
        },
        const SingleActivator(LogicalKeyboardKey.f3): () {
          final InboxPerson? p = _personCubit?.state.person;
          if (p != null) {
            widget.onBook?.call(p);
          }
        },
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_personOpen) {
            setState(() => _personOpen = false);
          } else if (id != null &&
              AppThreePane.layoutFor(MediaQuery.sizeOf(context).width) == AppPaneLayout.one) {
            widget.onBackToList();
          }
        },
      },
      child: body,
    );
  }
}

/// The banners and the three panes, with the open conversation's cubits.
class _Panes extends StatelessWidget {
  const _Panes({
    required this.conversationId,
    required this.factory,
    required this.drafts,
    required this.personOpen,
    required this.listFocus,
    required this.composerFocus,
    required this.searchFocus,
    required this.onOpen,
    required this.onBackToList,
    required this.onTogglePerson,
    required this.onClosePerson,
    required this.onFilters,
    required this.onPersonCubit,
    this.onOpenProfile,
    this.onBook,
    this.onHowToConnect,
  });

  final String? conversationId;
  final InboxFactory factory;
  final Map<String, String> drafts;
  final bool personOpen;
  final FocusNode listFocus;
  final FocusNode composerFocus;
  final FocusNode searchFocus;
  final ValueChanged<String> onOpen;
  final VoidCallback onBackToList;
  final VoidCallback onTogglePerson;
  final VoidCallback onClosePerson;
  final VoidCallback onFilters;
  final ValueChanged<PersonCubit?> onPersonCubit;
  final ValueChanged<String>? onOpenProfile;
  final ValueChanged<InboxPerson>? onBook;
  final VoidCallback? onHowToConnect;

  @override
  Widget build(BuildContext context) {
    final String? id = conversationId;
    final Widget list = ConversationList(
      selectedId: id,
      onOpen: onOpen,
      onFilters: onFilters,
      onEnter: composerFocus.requestFocus,
      onHowToConnect: onHowToConnect,
      focusNode: listFocus,
      searchFocus: searchFocus,
    );
    final Widget panes = id == null
        ? _frame(
            context,
            AppThreePane(
              list: list,
              thread: (BuildContext context, AppPaneLayout layout) =>
                  AppEmptyState(icon: AppIcons.chat, title: InboxStrings.stateNoSelection.tr()),
            ),
          )
        : BlocProvider<ThreadCubit>(
            key: ValueKey<String>('thread_$id'),
            create: (_) => factory.createThread(id)..start(),
            child: BlocSelector<ThreadCubit, ThreadState, String?>(
              selector: (ThreadState s) => s.conversation?.contactId,
              builder: (BuildContext context, String? contactId) {
                if (contactId == null) {
                  onPersonCubit(null);
                  return _frame(context, _three(context, list, id, null));
                }
                return BlocProvider<PersonCubit>(
                  key: ValueKey<String>('person_$contactId'),
                  create: (_) {
                    final PersonCubit p = factory.createPerson(contactId)..start();
                    onPersonCubit(p);
                    return p;
                  },
                  child: Builder(
                    builder: (BuildContext context) => _frame(
                      context,
                      _three(
                        context,
                        list,
                        id,
                        PersonPane(
                          canTag: factory.canTag,
                          canEdit: factory.canEditPerson,
                          onBook: onBook,
                          onOpenProfile: onOpenProfile,
                          onRegister: factory.registerLead == null
                              ? null
                              : (InboxPerson p) => factory.registerLead!(context, p),
                          onLink: factory.linkLead == null
                              ? null
                              : (InboxPerson p) => factory.linkLead!(context, p),
                          journeys: factory.journeys,
                          rating: factory.rating?.call(id),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          );
    return panes;
  }

  Widget _three(BuildContext context, Widget list, String id, Widget? person) => AppThreePane(
    list: list,
    showThread: true,
    personOpen: personOpen,
    onClosePerson: onClosePerson,
    person: person,
    thread: (BuildContext context, AppPaneLayout layout) => ThreadView(
      layout: layout,
      canReply: factory.canReply,
      draft: drafts[id] ?? '',
      onDraft: (String t) => drafts[id] = t,
      onBack: onBackToList,
      onDetails: onTogglePerson,
      onOpenProfile: onOpenProfile,
      composerFocus: composerFocus,
      flows: factory.flows,
      aiStrip: factory.aiStrip,
      teamPanel: factory.teamPanel,
      savedReplies: factory.savedReplies,
      manageReplies: factory.manageReplies,
      attach: factory.attach,
      fillReply: factory.fillReply,
      linkSame: factory.linkSame,
    ),
  );

  /// The connection and offline banners above the panes.
  Widget _frame(BuildContext context, Widget panes) {
    final AppColors c = context.colors;
    return BlocBuilder<InboxListCubit, InboxListState>(
      buildWhen: (InboxListState a, InboxListState b) =>
          a.online != b.online || a.connection != b.connection || a.loaded != b.loaded,
      builder: (BuildContext context, InboxListState s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (s.connection.broken)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
              child: AppBanner(
                key: const ValueKey<String>('inbox_broken'),
                message: InboxStrings.stateBroken.tr(),
                icon: AppIcons.warning,
                fg: c.danger,
                bg: c.dangerSoft,
              ),
            ),
          if (s.loaded && !s.online)
            AppBanner(
              key: const ValueKey<String>('inbox_offline'),
              message: InboxStrings.stateOffline.tr(),
              icon: AppIcons.syncOffline,
              fg: c.textSecondary,
              bg: c.surfaceSunken,
            ),
          Expanded(child: panes),
        ],
      ),
    );
  }
}
