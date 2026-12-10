import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/messaging/window_rules.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_conversation_tile.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_lead_chip.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/features/inbox/domain/entities/conversation_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/presentation/manager/inbox_list_cubit.dart';
import 'package:synapse/features/inbox/presentation/widgets/channel_chip.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';

/// The list pane: search, filters, the three tabs and the conversations (specs/016 "Conversation
/// list"), with its five states. ↑ and ↓ open the previous or next conversation; Enter goes to the
/// reply box.
class ConversationList extends StatelessWidget {
  const ConversationList({
    required this.selectedId,
    required this.onOpen,
    required this.onFilters,
    required this.onEnter,
    this.onHowToConnect,
    this.focusNode,
    this.searchFocus,
    super.key,
  });

  final String? selectedId;
  final ValueChanged<String> onOpen;
  final VoidCallback onFilters;

  /// Enter in the list: go to the reply box of the open conversation.
  final VoidCallback onEnter;

  /// "How to connect the number", for a member who may change the clinic's settings.
  final VoidCallback? onHowToConnect;
  final FocusNode? focusNode;

  /// The search box (Ctrl+K).
  final FocusNode? searchFocus;

  KeyEventResult _key(BuildContext context, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final List<ConversationEntity> rows = context.read<InboxListCubit>().state.conversations;
    final int at = rows.indexWhere((ConversationEntity c) => c.id == selectedId);
    if (e.logicalKey == LogicalKeyboardKey.arrowDown && rows.isNotEmpty) {
      onOpen(rows[(at + 1).clamp(0, rows.length - 1)].id);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowUp && rows.isNotEmpty) {
      onOpen(rows[(at - 1).clamp(0, rows.length - 1)].id);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter && selectedId != null) {
      onEnter();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final InboxListCubit cubit = context.read<InboxListCubit>();
    return BlocBuilder<InboxListCubit, InboxListState>(
      builder: (BuildContext context, InboxListState s) {
        final int filters = s.filter.activeCount;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(
                AppSizes.s12,
                AppSizes.s12,
                AppSizes.s12,
                AppSizes.s4,
              ),
              child: Row(
                spacing: AppSizes.s8,
                children: <Widget>[
                  Expanded(
                    child: AppTextField(
                      key: const ValueKey<String>('inbox_search'),
                      focusNode: searchFocus,
                      kind: AppTextFieldKind.search,
                      placeholder: InboxStrings.listSearch.tr(),
                      help: InboxStrings.listSearchHelp.tr(),
                      prefixIcon: AppIcons.search,
                      onChanged: cubit.setSearch,
                    ),
                  ),
                  AppButton(
                    key: const ValueKey<String>('inbox_filters'),
                    label: filters == 0
                        ? InboxStrings.listFilter.tr()
                        : InboxStrings.filtersActive.counted(filters),
                    icon: AppIcons.filter,
                    variant: filters == 0 ? AppButtonVariant.ghost : AppButtonVariant.soft,
                    onPressed: onFilters,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s4),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: AppTabs<InboxTab>(
                  value: s.filter.tab,
                  onChanged: cubit.setTab,
                  tabs: <AppTab<InboxTab>>[
                    AppTab<InboxTab>(
                      value: InboxTab.waiting,
                      label: s.waitingCount > 0
                          ? InboxStrings.listTabWaitingCount.tr(args: <String>['${s.waitingCount}'])
                          : InboxStrings.listTabWaiting.tr(),
                    ),
                    AppTab<InboxTab>(value: InboxTab.all, label: InboxStrings.listTabAll.tr()),
                    AppTab<InboxTab>(value: InboxTab.mine, label: InboxStrings.listTabMine.tr()),
                    // Messages we sent that never arrived: its own queue, so nobody stays unanswered
                    // without anyone knowing. Shown only when there is something in it (or it is open).
                    if (s.notDeliveredCount > 0 || s.filter.tab == InboxTab.notDelivered)
                      AppTab<InboxTab>(
                        value: InboxTab.notDelivered,
                        label: s.notDeliveredCount > 0
                            ? InboxStrings.listTabNotDeliveredCount.tr(
                                args: <String>['${s.notDeliveredCount}'],
                              )
                            : InboxStrings.listTabNotDelivered.tr(),
                      ),
                  ],
                ),
              ),
            ),
            // The ones that waited past the reply limit are also Reply lines in Desk, Do now.
            if (s.overdueCount > 0 && s.filter.tab == InboxTab.waiting)
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: AppSizes.s12,
                  vertical: AppSizes.s8,
                ),
                child: Text(
                  InboxStrings.listOverdue.tr(args: <String>['${s.overdueCount}']),
                  key: const ValueKey<String>('inbox_overdue'),
                  style: context.type.caption.copyWith(color: context.colors.danger),
                ),
              ),
            Divider(height: 1, color: context.colors.border),
            Expanded(
              child: Focus(
                focusNode: focusNode,
                onKeyEvent: (FocusNode _, KeyEvent e) => _key(context, e),
                child: _Body(
                  state: s,
                  selectedId: selectedId,
                  onOpen: onOpen,
                  onHowToConnect: onHowToConnect,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.state,
    required this.selectedId,
    required this.onOpen,
    required this.onHowToConnect,
  });

  final InboxListState state;
  final String? selectedId;
  final ValueChanged<String> onOpen;
  final VoidCallback? onHowToConnect;

  @override
  Widget build(BuildContext context) {
    final InboxListState s = state;
    final InboxListCubit cubit = context.read<InboxListCubit>();
    if (!s.loaded) {
      return const Padding(padding: EdgeInsets.all(AppSizes.s12), child: AppSkeleton(rows: 6));
    }
    if (s.failure != null && s.conversations.isEmpty) {
      return AppErrorState(
        message: InboxStrings.stateError.tr(),
        retryLabel: InboxStrings.stateRetry.tr(),
        onRetry: cubit.retry,
      );
    }
    if (s.conversations.isEmpty) {
      return _Empty(state: s, onHowToConnect: onHowToConnect);
    }
    final String lang = Localizations.localeOf(context).languageCode;
    return NotificationListener<ScrollNotification>(
      onNotification: (ScrollNotification n) {
        if (n.metrics.extentAfter < 300) {
          cubit.loadMore();
        }
        return false;
      },
      child: ListView.builder(
        key: const PageStorageKey<String>('inbox_list'),
        itemCount: s.conversations.length + (s.loadingMore ? 1 : 0),
        itemBuilder: (BuildContext context, int i) {
          if (i >= s.conversations.length) {
            return Padding(
              padding: const EdgeInsets.all(AppSizes.s12),
              child: Text(
                InboxStrings.listLoadingMore.tr(),
                textAlign: TextAlign.center,
                style: context.type.caption.copyWith(color: context.colors.textMuted),
              ),
            );
          }
          final ConversationEntity c = s.conversations[i];
          final DateTime? waiting = c.waitingSince;
          return AppConversationTile(
            key: ValueKey<String>('conversation_${c.id}'),
            name: c.name,
            phone: c.address,
            preview: c.preview,
            ours: c.lastOurs,
            media: InboxLabels.media(c.lastKind),
            time: InboxLabels.listTime(c.lastMessageAt, s.now.toLocal(), lang),
            unreadCount: c.unreadCount,
            temperature: InboxLabels.temperature(c.temperature),
            temperatureReason: InboxLabels.temperatureReason(c.temperature, c.engagement),
            waitingFor: waiting == null ? null : s.now.difference(waiting),
            window: WindowRules.at(
              now: s.now,
              windowEndsAt: c.windowEndsAt,
              freeEndsAt: c.freeEndsAt,
            ),
            selected: c.id == selectedId,
            badges: <Widget>[
              if (c.isLead) const AppLeadChip(),
              if (c.channel.isMeta) ChannelChip(c.channel),
            ],
            onPressed: () => onOpen(c.id),
          );
        },
      ),
    );
  }
}

/// No row: first use, a tab with nobody, or a filter that matches nothing.
class _Empty extends StatelessWidget {
  const _Empty({required this.state, required this.onHowToConnect});

  final InboxListState state;
  final VoidCallback? onHowToConnect;

  @override
  Widget build(BuildContext context) {
    final InboxListState s = state;
    if (s.filter.isNarrowed) {
      return AppEmptyState(
        icon: AppIcons.search,
        title: InboxStrings.stateEmptyFilter.tr(),
        action: s.filter.activeCount == 0
            ? null
            : AppButton(
                label: InboxStrings.filtersClear.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => context.read<InboxListCubit>().setFilter(s.filter.cleared()),
              ),
      );
    }
    final bool neverConnected = !s.connection.connected && !s.connection.broken;
    if (!neverConnected && s.filter.tab == InboxTab.waiting) {
      return AppEmptyState(icon: AppIcons.checkCircle, title: InboxStrings.stateEmptyWaiting.tr());
    }
    if (!neverConnected && s.filter.tab == InboxTab.notDelivered) {
      return AppEmptyState(
        icon: AppIcons.checkCircle,
        title: InboxStrings.stateEmptyNotDelivered.tr(),
      );
    }
    if (!neverConnected && s.filter.tab == InboxTab.mine) {
      return AppEmptyState(icon: AppIcons.chat, title: InboxStrings.stateEmptyMine.tr());
    }
    final VoidCallback? connect = onHowToConnect;
    return AppEmptyState(
      icon: AppIcons.chat,
      figure: HairlineFigureKind.phone,
      title: InboxStrings.stateEmpty.tr(),
      body: neverConnected && connect == null ? InboxStrings.stateEmptyOthers.tr() : null,
      action: neverConnected && connect != null
          ? AppButton(
              label: InboxStrings.stateHowToConnect.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: connect,
            )
          : null,
    );
  }
}
