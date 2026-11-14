import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' as intl;
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/sync_issues/presentation/issue_sheet.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/manager/sync_issues_cubit.dart';

/// Builds the cubit for one item's actions (provided by the route, replaced in tests).
typedef IssueActionCubitFactory = IssueActionCubit Function(String issueId);

/// "Needs attention": the changes the clinic could not accept, each opening a sheet that says
/// what it was, why it was refused and what can be done.
class NeedsAttentionScreen extends StatelessWidget {
  const NeedsAttentionScreen({required this.canDiscard, required this.createAction, super.key});

  /// Whether the member working now may set a change aside (`sync.discard`).
  final bool canDiscard;
  final IssueActionCubitFactory createAction;

  static String when(BuildContext context, DateTime? at) => at == null
      ? '—'
      : intl.DateFormat.yMMMd(context.locale.languageCode).add_jm().format(at.toLocal());

  static String title(SyncIssueEntity i) {
    final String who = (i.patientName ?? i.patientCode ?? '').trim();
    final String kind = SyncStrings.kindKey(i.kind).tr();
    return who.isEmpty ? kind : '$kind · $who';
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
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
        ),
        Expanded(
          child: BlocBuilder<SyncIssuesCubit, StreamState<List<SyncIssueEntity>>>(
            builder: (BuildContext context, StreamState<List<SyncIssueEntity>> state) {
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
              final List<SyncIssueEntity> items = state.data;
              if (items.isEmpty) {
                return AppEmptyState(
                  icon: AppIcons.syncUpToDate,
                  title: SyncStrings.attentionEmptyTitle.tr(),
                  body: SyncStrings.attentionEmptyBody.tr(),
                );
              }
              return Align(
                alignment: AlignmentDirectional.topStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
                  child: AppCard(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s4),
                      itemBuilder: (BuildContext context, int i) {
                        final SyncIssueEntity item = items[i];
                        return AppListTile(
                          key: ValueKey<String>('issue_${item.id}'),
                          title: title(item),
                          subtitle: Text(
                            SyncStrings.reasonKey(item.reasonCode).tr(),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.type.caption.copyWith(color: c.textMuted),
                          ),
                          leading: Icon(AppIcons.syncAttention, size: 20, color: c.danger),
                          onPressed: () => showIssueSheet(
                            context,
                            issue: item,
                            canDiscard: canDiscard,
                            createCubit: () => createAction(item.id),
                          ),
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
