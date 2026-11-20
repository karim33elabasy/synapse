import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/manager/approvals_inbox_cubit.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// Pending requests a manager can approve or reject from this PC (`/approvals`).
class ApprovalsInbox extends StatelessWidget {
  const ApprovalsInbox({required this.myDiscountLimitPct, super.key});

  /// The signed-in approver's own discount limit, shown beside a discount request.
  final int myDiscountLimitPct;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ApprovalsInboxCubit, ApprovalsInboxState>(
      listenWhen: (ApprovalsInboxState a, ApprovalsInboxState b) => a.decided != b.decided,
      listener: (BuildContext context, ApprovalsInboxState s) => AppToast.show(
        context,
        message:
            (s.lastApproved
                    ? ApprovalStrings.approvalsDecidedApproved
                    : ApprovalStrings.approvalsDecidedRejected)
                .tr(),
      ),
      builder: (BuildContext context, ApprovalsInboxState s) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(title: ApprovalStrings.approvalsTitle.tr()),
            if (s.failure != null && s.status == InboxStatus.ready)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                child: Text(
                  _errorKey(s.failure!).tr(),
                  key: const ValueKey<String>('inbox_failure'),
                  style: context.type.body.copyWith(color: context.colors.danger),
                ),
              ),
            Expanded(
              child: OnlineScope(
                builder: (BuildContext context, bool online) => _body(context, s, online),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, ApprovalsInboxState s, bool online) {
    switch (s.status) {
      case InboxStatus.loading:
        return const AppSkeleton();
      case InboxStatus.error:
        return AppErrorState(
          message: ApprovalStrings.approvalsError.tr(),
          retryLabel: ErrorStrings.tryAgain.tr(),
          onRetry: context.read<ApprovalsInboxCubit>().start,
        );
      case InboxStatus.ready:
        if (s.items.isEmpty) {
          return AppEmptyState(
            icon: AppIcons.checkCircle,
            title: ApprovalStrings.approvalsEmpty.tr(),
          );
        }
        return ListView.separated(
          itemCount: s.items.length + (online ? 0 : 1),
          separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s12),
          itemBuilder: (BuildContext context, int i) {
            if (!online && i == 0) {
              return Text(
                ApprovalStrings.approvalsOfflineStale.tr(),
                key: const ValueKey<String>('inbox_offline'),
                style: context.type.body.copyWith(color: context.colors.warning),
              );
            }
            final Approval a = s.items[online ? i : i - 1];
            return _ApprovalCard(
              approval: a,
              summary: approvalSummary(a, myDiscountLimitPct),
              busy: s.busyId == a.id,
              locked: s.busyId != null,
            );
          },
        );
    }
  }
}

/// One-line description of what is being asked for.
String approvalSummary(Approval a, int myDiscountLimitPct) {
  String money(int? minor) => ((minor ?? 0) / 100).toStringAsFixed(2);
  switch (a.kind) {
    case ApprovalKind.discount:
      return ApprovalStrings.approvalsDiscountOver.tr(
        args: <String>[_pct(a.pct ?? 0), '$myDiscountLimitPct'],
      );
    case ApprovalKind.refund:
      return ApprovalStrings.approvalsRefundOver.tr(args: <String>[money(a.amountMinor)]);
    case ApprovalKind.voidBill:
      return ApprovalStrings.approvalsVoidOver.tr(args: <String>[money(a.amountMinor)]);
    case ApprovalKind.lateChange:
      return ApprovalStrings.approvalsLateChange.tr(args: const <String>['—']);
    case ApprovalKind.overbook:
      return ApprovalStrings.approvalKindOverbook.tr();
    case ApprovalKind.collect:
      return ApprovalStrings.approvalsCollectOver.tr(args: <String>[money(a.amountMinor)]);
    case ApprovalKind.expense:
      return ApprovalStrings.approvalsExpenseOver.tr(args: <String>[money(a.amountMinor)]);
    case ApprovalKind.doctorAdvance:
      return ApprovalStrings.approvalsDoctorAdvanceOver.tr(args: <String>[money(a.amountMinor)]);
  }
}

String _errorKey(Failure f) {
  switch (f.messageKey) {
    case 'approvals.err_self':
    case 'approvals.err_limit':
    case 'approvals.err_branch':
    case 'approvals.err_not_pending':
    case 'approvals.err_reason':
    case 'approvals.err_mode':
      return f.messageKey;
  }
  return ApprovalStrings.approvalsErrGeneric;
}

class _ApprovalCard extends StatelessWidget {
  const _ApprovalCard({
    required this.approval,
    required this.summary,
    required this.busy,
    required this.locked,
  });

  final Approval approval;
  final String summary;
  final bool busy;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final ApprovalsInboxCubit cubit = context.read<ApprovalsInboxCubit>();
    return AppCard(
      key: ValueKey<String>('approval_${approval.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(summary, style: context.type.body),
          Text(approval.reason, style: context.type.body.copyWith(color: context.colors.textMuted)),
          Row(
            spacing: AppSizes.s8,
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              AppButton(
                key: ValueKey<String>('reject_${approval.id}'),
                label: ApprovalStrings.approvalsReject.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: locked
                    ? null
                    : () async {
                        final String? why = await _askReason(context);
                        if (why != null) {
                          await cubit.decide(approval, ok: false, rejectReason: why);
                        }
                      },
              ),
              AppButton(
                key: ValueKey<String>('approve_${approval.id}'),
                label: ApprovalStrings.approvalsApprove.tr(),
                isLoading: busy,
                onPressed: locked ? null : () => cubit.decide(approval, ok: true),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<String?> _askReason(BuildContext context) => showDialog<String>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext _) => const _RejectReasonDialog(),
  );
}

class _RejectReasonDialog extends StatefulWidget {
  const _RejectReasonDialog();

  @override
  State<_RejectReasonDialog> createState() => _RejectReasonDialogState();
}

class _RejectReasonDialogState extends State<_RejectReasonDialog> {
  final TextEditingController _c = TextEditingController();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: ApprovalStrings.approvalsReject.tr(),
      body: AppTextField(
        key: const ValueKey<String>('reject_reason'),
        controller: _c,
        label: ApprovalStrings.approvalsRejectReason.tr(),
        maxLength: 200,
        autofocus: true,
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('reject_confirm'),
          label: ApprovalStrings.approvalsReject.tr(),
          variant: AppButtonVariant.danger,
          onPressed: () {
            final String t = _c.text.trim();
            if (t.isNotEmpty) Navigator.of(context).pop(t);
          },
        ),
      ],
    );
  }
}

/// 10.0 -> "10", 12.5 -> "12.5".
String _pct(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
