import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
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
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/sync_issues/presentation/issue_sheet.dart';
import 'package:synapse/features/sync_issues/presentation/issue_text.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/manager/sync_issues_cubit.dart';

/// Builds the cubit for the actions of one item or one group (provided by the route, replaced in
/// tests); [issueIds] are the items it is about.
typedef IssueActionCubitFactory = IssueActionCubit Function(List<String> issueIds);

/// "Needs attention": the changes the clinic could not accept. Changes that say the same thing are one
/// row with a count; each row says what kind of record, which one, what was done, when, by whom and
/// why, and opens a sheet with the details and what to do next. A member allowed to may dismiss a row
/// or clear all of them (only the notice on this PC goes).
class NeedsAttentionScreen extends StatelessWidget {
  const NeedsAttentionScreen({required this.canDiscard, required this.createAction, super.key});

  /// Whether the member working now may clear notices and set changes aside (`sync.discard`).
  final bool canDiscard;
  final IssueActionCubitFactory createAction;

  static String when(BuildContext context, DateTime? at) => IssueText.when(context, at);

  static String title(SyncIssueEntity i) => IssueText.title(i);

  Future<void> _clearAll(BuildContext context, List<SyncIssueEntity> items) async {
    final SyncIssuesCubit cubit = context.read<SyncIssuesCubit>();
    final bool ok = await showAppConfirm(
      context,
      title: SyncStrings.clearTitle.tr(),
      body: SyncStrings.clearBody.counted(items.length),
      confirmLabel: SyncStrings.clearConfirm.tr(),
      cancelLabel: CommonStrings.cancel.tr(),
      danger: true,
    );
    if (!ok || !context.mounted) {
      return;
    }
    final Failure? f = await cubit.dismiss(<String>[for (final SyncIssueEntity i in items) i.id]);
    if (context.mounted) {
      AppToast.show(
        context,
        message: (f == null ? SyncStrings.clearDone : f.messageKey).tr(),
        tone: f == null ? AppTone.success : AppTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SyncIssuesCubit, StreamState<List<SyncIssueEntity>>>(
      builder: (BuildContext context, StreamState<List<SyncIssueEntity>> state) {
        final List<SyncIssueEntity> items = state is SuccessStreamState<List<SyncIssueEntity>>
            ? state.data
            : const <SyncIssueEntity>[];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('back_from_attention'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: () => context.go(AppRoutes.patients),
              ),
              title: SyncStrings.attentionTitle.tr(),
              subtitle: SyncStrings.attentionIntro.tr(),
              primaryAction: canDiscard && items.isNotEmpty
                  ? AppButton(
                      key: const ValueKey<String>('attention_clear_all'),
                      label: SyncStrings.dismissAll.tr(),
                      icon: AppIcons.dismiss,
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _clearAll(context, items),
                    )
                  : null,
            ),
            Expanded(child: _body(context, state, items)),
          ],
        );
      },
    );
  }

  Widget _body(
    BuildContext context,
    StreamState<List<SyncIssueEntity>> state,
    List<SyncIssueEntity> items,
  ) {
    if (state is FailureStreamState<List<SyncIssueEntity>>) {
      return AppErrorState(
        message: state.failure.messageKey.tr(),
        retryLabel: ErrorStrings.tryAgain.tr(),
        onRetry: () => context.read<SyncIssuesCubit>().watch(),
      );
    }
    if (state is! SuccessStreamState<List<SyncIssueEntity>>) {
      return const AppSkeleton(rows: 3);
    }
    if (items.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.syncUpToDate,
        title: SyncStrings.attentionEmptyTitle.tr(),
        body: SyncStrings.attentionEmptyBody.tr(),
      );
    }
    final List<SyncIssueGroup> groups = groupSyncIssues(items);
    return Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
        child: AppCard(
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: groups.length,
            separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s4),
            itemBuilder: (BuildContext context, int i) =>
                _GroupRow(group: groups[i], canDiscard: canDiscard, createAction: createAction),
          ),
        ),
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  const _GroupRow({required this.group, required this.canDiscard, required this.createAction});

  final SyncIssueGroup group;
  final bool canDiscard;
  final IssueActionCubitFactory createAction;

  Future<void> _dismiss(BuildContext context) async {
    final Failure? f = await context.read<SyncIssuesCubit>().dismiss(group.ids);
    if (context.mounted) {
      AppToast.show(
        context,
        message: (f == null ? SyncStrings.dismissed : f.messageKey).tr(),
        tone: f == null ? AppTone.success : AppTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final SyncIssueEntity latest = group.latest;
    final bool manyRecords = group.issues.length > 1;
    final String subject = manyRecords
        ? SyncStrings.recordsCount.counted(group.issues.length)
        : IssueText.subject(context, latest);
    final String meta = <String>[
      SyncStrings.lastAt.tr(args: <String>[IssueText.when(context, group.latestAt)]),
      if (group.memberNames.isNotEmpty)
        SyncStrings.byWho.tr(args: <String>[group.memberNames.take(2).join(', ')]),
    ].join(' · ');
    return AppListTile(
      key: ValueKey<String>('issue_${latest.id}'),
      title: IssueText.title(latest),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (subject.isNotEmpty)
            Text(
              subject,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.body.copyWith(color: c.textPrimary),
            ),
          Text(
            IssueText.reason(latest),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.caption.copyWith(color: c.textMuted),
          ),
          Text(
            '$meta · ${SyncStrings.codeLine.tr(args: <String>[IssueText.code(latest)])}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.type.caption.copyWith(color: c.textMuted),
          ),
        ],
      ),
      leading: Icon(AppIcons.syncAttention, size: 20, color: c.danger),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (group.count > 1)
            AppStatusChip(
              key: ValueKey<String>('issue_count_${latest.id}'),
              label: SyncStrings.countTimes.tr(args: <String>['${group.count}']),
              tone: AppTone.danger,
            ),
          if (canDiscard)
            AppIconButton(
              key: ValueKey<String>('issue_dismiss_${latest.id}'),
              icon: AppIcons.dismiss,
              tooltip: SyncStrings.dismiss.tr(),
              onPressed: () => _dismiss(context),
            ),
        ],
      ),
      onPressed: () => showIssueSheet(
        context,
        group: group,
        canDiscard: canDiscard,
        createCubit: () => createAction(group.ids),
      ),
    );
  }
}
