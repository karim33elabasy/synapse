import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/ai_agent_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/ai_agent/data/ai_agent_remote.dart';

class CommentsState extends Equatable {
  const CommentsState({
    this.loading = true,
    this.queueOnly = true,
    this.comments = const <Map<String, dynamic>>[],
    this.rules = const <Map<String, dynamic>>[],
    this.busyId,
    this.error,
  });

  final bool loading;
  final bool queueOnly;
  final List<Map<String, dynamic>> comments;
  final List<Map<String, dynamic>> rules;
  final String? busyId;
  final String? error;

  CommentsState copyWith({
    bool? loading,
    bool? queueOnly,
    List<Map<String, dynamic>>? comments,
    List<Map<String, dynamic>>? rules,
    String? Function()? busyId,
    String? Function()? error,
  }) => CommentsState(
    loading: loading ?? this.loading,
    queueOnly: queueOnly ?? this.queueOnly,
    comments: comments ?? this.comments,
    rules: rules ?? this.rules,
    busyId: busyId == null ? this.busyId : busyId(),
    error: error == null ? this.error : error(),
  );

  @override
  List<Object?> get props => <Object?>[loading, queueOnly, comments, rules, busyId, error];
}

/// The comments of the clinic's Facebook Page and Instagram (specs/028 US4): the moderation queue,
/// replies by hand (public or private), hide / delete, and the rules the AI follows.
class CommentsCubit extends Cubit<CommentsState> {
  CommentsCubit({required this.remote, required this.canReply, required this.canEditRules})
    : super(const CommentsState());

  final AiAgentRemote remote;
  final bool canReply;
  final bool canEditRules;

  String _key(Object e) => e is AiAgentFailure ? e.key : 'ai_agent.error.generic';

  Future<void> load() async {
    try {
      final List<Map<String, dynamic>> list = await remote.comments(queueOnly: state.queueOnly);
      final List<Map<String, dynamic>> rules = await remote.commentRules();
      emit(state.copyWith(loading: false, comments: list, rules: rules, error: () => null));
    } catch (e) {
      emit(state.copyWith(loading: false, error: () => _key(e)));
    }
  }

  Future<void> setQueueOnly(bool v) async {
    emit(state.copyWith(queueOnly: v, loading: true));
    await load();
  }

  Future<bool> act(String id, String kind, {String? text}) async {
    emit(state.copyWith(busyId: () => id, error: () => null));
    try {
      await remote.commentAction(id, kind, text: text);
      emit(state.copyWith(busyId: () => null));
      await load();
      return true;
    } catch (e) {
      emit(state.copyWith(busyId: () => null, error: () => _key(e)));
      return false;
    }
  }

  Future<void> saveRule(String? id, Map<String, Object?> rule) async {
    try {
      await remote.saveCommentRule(id, rule);
      await load();
    } catch (e) {
      emit(state.copyWith(error: () => _key(e)));
    }
  }

  Future<void> deleteRule(String id) async {
    try {
      await remote.deleteCommentRule(id);
      await load();
    } catch (e) {
      emit(state.copyWith(error: () => _key(e)));
    }
  }
}

enum _View { queue, all, rules }

class CommentsScreen extends StatefulWidget {
  const CommentsScreen({this.onBack, super.key});

  /// Back to Settings; null when the screen sits inside the Inbox (no page header there).
  final VoidCallback? onBack;

  @override
  State<CommentsScreen> createState() => _CommentsScreenState();
}

class _CommentsScreenState extends State<CommentsScreen> {
  _View _view = _View.queue;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CommentsCubit, CommentsState>(
      builder: (BuildContext context, CommentsState s) {
        final CommentsCubit cubit = context.read<CommentsCubit>();
        final AppColors c = context.colors;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (widget.onBack != null)
              AppPageHeader(
                leading: AppIconButton(
                  key: const ValueKey<String>('comments_back'),
                  icon: AppIcons.back(context),
                  tooltip: CommonStrings.back.tr(),
                  onPressed: widget.onBack,
                ),
                title: AiAgentStrings.commentsTitle.tr(),
                help: AiAgentStrings.commentsHelp.tr(),
              ),
            AppTabs<_View>(
              tabs: <AppTab<_View>>[
                AppTab<_View>(value: _View.queue, label: AiAgentStrings.commentsQueue.tr()),
                AppTab<_View>(value: _View.all, label: AiAgentStrings.commentsAll.tr()),
                AppTab<_View>(value: _View.rules, label: AiAgentStrings.commentsRules.tr()),
              ],
              value: _view,
              onChanged: (_View v) {
                setState(() => _view = v);
                if (v != _View.rules) {
                  cubit.setQueueOnly(v == _View.queue);
                }
              },
            ),
            if (s.error != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
                child: AppBanner(
                  message: s.error!.tr(),
                  icon: AppIcons.warning,
                  fg: c.warning,
                  bg: c.warningSoft,
                ),
              ),
            Expanded(
              child: s.loading
                  ? const AppSkeleton()
                  : _view == _View.rules
                  ? _Rules(s: s)
                  : s.comments.isEmpty
                  ? AppEmptyState(
                      icon: AppIcons.chat,
                      title: AiAgentStrings.commentsEmpty.tr(),
                      body: AiAgentStrings.commentsEmptyBody.tr(),
                    )
                  : ListView(
                      padding: const EdgeInsetsDirectional.only(
                        top: AppSizes.s12,
                        bottom: AppSizes.s24,
                      ),
                      children: <Widget>[
                        for (final Map<String, dynamic> m in s.comments) _CommentCard(m: m, s: s),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _CommentCard extends StatelessWidget {
  const _CommentCard({required this.m, required this.s});

  final Map<String, dynamic> m;
  final CommentsState s;

  Future<void> _write(BuildContext context, String kind) async {
    final TextEditingController ctrl = TextEditingController();
    final String? text = await showAppDialog<String>(
      context,
      builder: (BuildContext ctx) => AppDialog(
        title: (kind == 'dm' ? AiAgentStrings.commentDm : AiAgentStrings.commentReply).tr(),
        body: AppTextField(
          controller: ctrl,
          autofocus: true,
          maxLength: 1000,
          minLines: 3,
          maxLines: 8,
          description:
              (kind == 'dm' ? AiAgentStrings.commentDmDesc : AiAgentStrings.commentReplyDesc).tr(),
        ),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.cancel.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          AppButton(
            label: AiAgentStrings.send.tr(),
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (text != null && text.isNotEmpty && context.mounted) {
      if (await context.read<CommentsCubit>().act(m['id'] as String, kind, text: text) &&
          context.mounted) {
        AppToast.show(context, message: AiAgentStrings.sent.tr());
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final CommentsCubit cubit = context.read<CommentsCubit>();
    final AppColors c = context.colors;
    final String id = m['id'] as String;
    final bool busy = s.busyId == id;
    final bool can = cubit.canReply;
    final bool hidden = m['hidden'] == true;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s8,
          children: <Widget>[
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                Text((m['from_name'] as String?) ?? '-', style: context.type.bodyStrong),
                AppStatusChip(label: 'ai_agent.platform.${m['platform']}'.tr()),
                if (m['ad_id'] != null)
                  AppStatusChip(label: AiAgentStrings.fromAd.tr(), tone: AppTone.info),
                if (m['category'] != null)
                  AppStatusChip(
                    label: 'ai_agent.category.${m['category']}'.tr(),
                    tone: switch (m['category']) {
                      'complaint' || 'abuse' || 'spam' => AppTone.danger,
                      'price' || 'booking' || 'question' => AppTone.primary,
                      _ => AppTone.neutral,
                    },
                  ),
                AppStatusChip(
                  label: 'ai_agent.comment_state.${m['state']}'.tr(),
                  tone: m['state'] == 'replied' ? AppTone.success : AppTone.neutral,
                ),
              ],
            ),
            SelectableText((m['body'] as String?) ?? '', style: context.type.body),
            if (m['reply_text'] != null)
              Text(
                AiAgentStrings.repliedBy.tr(
                  args: <String>['ai_agent.by.${m['replied_by']}'.tr(), m['reply_text'] as String],
                ),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
            if (m['error'] != null)
              Text(
                'ai_agent.problem.${m['error']}'.tr(),
                style: context.type.caption.copyWith(color: c.danger),
              ),
            if (can)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  if (m['reply_text'] == null)
                    AppButton(
                      key: ValueKey<String>('reply_$id'),
                      label: AiAgentStrings.commentReply.tr(),
                      isLoading: busy,
                      onPressed: busy ? null : () => _write(context, 'reply'),
                    ),
                  if (m['dm_at'] == null)
                    AppButton(
                      label: AiAgentStrings.commentDm.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: busy ? null : () => _write(context, 'dm'),
                    ),
                  AppButton(
                    label: (hidden ? AiAgentStrings.unhide : AiAgentStrings.hide).tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: busy ? null : () => cubit.act(id, hidden ? 'unhide' : 'hide'),
                  ),
                  AppButton(
                    label: AiAgentStrings.delete.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: busy
                        ? null
                        : () async {
                            if (await showAppConfirm(
                              context,
                              title: AiAgentStrings.deleteConfirm.tr(),
                              confirmLabel: AiAgentStrings.delete.tr(),
                              cancelLabel: CommonStrings.cancel.tr(),
                              danger: true,
                            )) {
                              await cubit.act(id, 'delete');
                            }
                          },
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class _Rules extends StatelessWidget {
  const _Rules({required this.s});

  final CommentsState s;

  Future<void> _add(BuildContext context) async {
    String match = 'price';
    String action = 'reply_dm';
    final TextEditingController words = TextEditingController();
    final TextEditingController reply = TextEditingController();
    final bool? ok = await showAppDialog<bool>(
      context,
      builder: (BuildContext ctx) => StatefulBuilder(
        builder: (BuildContext ctx, StateSetter set) => AppDialog(
          title: AiAgentStrings.ruleAdd.tr(),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s8,
            children: <Widget>[
              Text(AiAgentStrings.ruleWhen.tr(), style: ctx.type.label),
              Wrap(
                spacing: AppSizes.s4,
                runSpacing: AppSizes.s4,
                children: <Widget>[
                  for (final String x in <String>[
                    'any',
                    'question',
                    'price',
                    'booking',
                    'complaint',
                    'spam',
                    'words',
                  ])
                    AppChip(
                      label: 'ai_agent.rule_match.$x'.tr(),
                      selected: match == x,
                      onPressed: () => set(() => match = x),
                    ),
                ],
              ),
              if (match == 'words')
                AppTextField(
                  controller: words,
                  label: AiAgentStrings.ruleWords.tr(),
                  maxLength: 600,
                ),
              Text(AiAgentStrings.ruleThen.tr(), style: ctx.type.label),
              Wrap(
                spacing: AppSizes.s4,
                runSpacing: AppSizes.s4,
                children: <Widget>[
                  for (final String x in <String>[
                    'reply',
                    'reply_dm',
                    'dm',
                    'hide',
                    'delete',
                    'queue',
                  ])
                    AppChip(
                      label: 'ai_agent.rule_action.$x'.tr(),
                      selected: action == x,
                      onPressed: () => set(() => action = x),
                    ),
                ],
              ),
              if (action == 'reply' || action == 'reply_dm' || action == 'dm')
                AppTextField(
                  controller: reply,
                  label: AiAgentStrings.ruleText.tr(),
                  description: AiAgentStrings.ruleTextDesc.tr(),
                  maxLength: 1000,
                  minLines: 2,
                  maxLines: 5,
                ),
            ],
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(ctx).pop(false),
            ),
            AppButton(label: CommonStrings.save.tr(), onPressed: () => Navigator.of(ctx).pop(true)),
          ],
        ),
      ),
    );
    final String w = words.text, r = reply.text.trim();
    words.dispose();
    reply.dispose();
    if (ok != true || !context.mounted) {
      return;
    }
    await context.read<CommentsCubit>().saveRule(null, <String, Object?>{
      'scope': 'all',
      'match': match,
      'words': w
          .split(RegExp('[,،\n]'))
          .map((String x) => x.trim())
          .where((String x) => x.isNotEmpty)
          .toList(),
      'action': action,
      'reply_text': action == 'dm' ? null : (r.isEmpty ? null : r),
      'dm_text': action == 'dm' || action == 'reply_dm' ? (r.isEmpty ? null : r) : null,
      'sort': s.rules.length,
    });
  }

  @override
  Widget build(BuildContext context) {
    final CommentsCubit cubit = context.read<CommentsCubit>();
    return ListView(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12, bottom: AppSizes.s24),
      children: <Widget>[
        Text(AiAgentStrings.rulesIntro.tr(), style: context.type.body),
        const SizedBox(height: AppSizes.s12),
        if (cubit.canEditRules)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('rule_add'),
              label: AiAgentStrings.ruleAdd.tr(),
              icon: AppIcons.add,
              onPressed: () => _add(context),
            ),
          ),
        const SizedBox(height: AppSizes.s12),
        for (final Map<String, dynamic> r in s.rules)
          AppListTile(
            key: ValueKey<String>('rule_${r['id']}'),
            title: AiAgentStrings.ruleLine.tr(
              args: <String>[
                'ai_agent.rule_match.${r['match']}'.tr(),
                'ai_agent.rule_action.${r['action']}'.tr(),
              ],
            ),
            subtitle: Text(((r['words'] as List<dynamic>?) ?? const <dynamic>[]).join('، ')),
            description: (r['reply_text'] ?? r['dm_text'] ?? AiAgentStrings.ruleAiWrites.tr())
                .toString(),
            trailing: cubit.canEditRules
                ? AppIconButton(
                    icon: AppIcons.close,
                    tooltip: AiAgentStrings.delete.tr(),
                    onPressed: () => cubit.deleteRule(r['id'] as String),
                  )
                : null,
          ),
      ],
    );
  }
}
