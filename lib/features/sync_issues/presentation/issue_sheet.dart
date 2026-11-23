import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';
import 'package:synapse/features/sync_issues/presentation/needs_attention_screen.dart';

/// Opens one refused change beside the list: what it was, who made it, when, why it was
/// refused, and the choices (try again; for an owner, set it aside with a reason).
Future<void> showIssueSheet(
  BuildContext context, {
  required SyncIssueEntity issue,
  required bool canDiscard,
  required IssueActionCubit Function() createCubit,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<IssueActionCubit>(
        create: (_) => createCubit(),
        child: BlocConsumer<IssueActionCubit, IssueActionState>(
          listener: (BuildContext context, IssueActionState state) {
            if (state is IssueActionDone) {
              Navigator.of(sheet).pop();
              AppToast.show(
                context,
                message:
                    (state.outcome == IssueOutcome.retried
                            ? SyncStrings.retried
                            : SyncStrings.discarded)
                        .tr(),
                tone: AppTone.success,
              );
            }
          },
          builder: (BuildContext context, IssueActionState state) => _IssueBody(
            issue: issue,
            canDiscard: canDiscard,
            state: state,
            onClose: () {
              Navigator.of(sheet).pop();
            },
          ),
        ),
      );
    },
  );
}

class _IssueBody extends StatefulWidget {
  const _IssueBody({
    required this.issue,
    required this.canDiscard,
    required this.state,
    required this.onClose,
  });

  final SyncIssueEntity issue;
  final bool canDiscard;
  final IssueActionState state;
  final VoidCallback onClose;

  @override
  State<_IssueBody> createState() => _IssueBodyState();
}

/// Whether the licence lets this PC write now; true where no licence cubit is provided.
bool _licenceCanWrite(BuildContext context) {
  try {
    return context.select((LicenceCubit c) => c.state.canWrite);
  } on Object {
    return true;
  }
}

class _IssueBodyState extends State<_IssueBody> {
  final TextEditingController _reason = TextEditingController();
  bool _discarding = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final SyncIssueEntity issue = widget.issue;
    final bool busy = widget.state is IssueActionBusy;
    final Failure? failure = widget.state is IssueActionIdle
        ? (widget.state as IssueActionIdle).failure
        : null;
    final bool reasonMissing = failure is ValidationFailure;
    // A change parked because the licence had ended can be sent again only once it can write.
    final bool waitingForLicence =
        issue.reasonCode == 'licence_ended' && !_licenceCanWrite(context);
    return AppSideSheet(
      title: SyncStrings.sheetTitle.tr(),
      closeTooltip: SyncStrings.close.tr(),
      onCloseRequested: widget.onClose,
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (_discarding) ...<Widget>[
            AppButton(
              key: const ValueKey<String>('discard_cancel'),
              label: SyncStrings.close.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: busy ? null : () => setState(() => _discarding = false),
            ),
            AppButton(
              key: const ValueKey<String>('discard_confirm'),
              label: SyncStrings.discardConfirm.tr(),
              variant: AppButtonVariant.danger,
              isLoading: busy,
              onPressed: busy ? null : () => context.read<IssueActionCubit>().discard(_reason.text),
            ),
          ] else ...<Widget>[
            if (widget.canDiscard)
              AppButton(
                key: const ValueKey<String>('issue_discard'),
                label: SyncStrings.discard.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: busy ? null : () => setState(() => _discarding = true),
              ),
            AppButton(
              key: const ValueKey<String>('issue_retry'),
              label: SyncStrings.retry.tr(),
              icon: AppIcons.syncWaiting,
              isLoading: busy,
              onPressed: busy || waitingForLicence
                  ? null
                  : () => context.read<IssueActionCubit>().retry(),
            ),
          ],
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          AppInfoRow(label: SyncStrings.sheetWhat.tr(), value: NeedsAttentionScreen.title(issue)),
          AppInfoRow(
            label: SyncStrings.sheetWho.tr(),
            value: (issue.memberName ?? '').isEmpty
                ? SyncStrings.sheetSomeone.tr()
                : memberNameLabel(issue.memberName!),
          ),
          AppInfoRow(
            label: SyncStrings.sheetWhen.tr(),
            value: NeedsAttentionScreen.when(context, issue.madeAt),
          ),
          AppInfoRow(
            label: SyncStrings.sheetWhy.tr(),
            value: SyncStrings.reasonKey(issue.reasonCode).tr(),
          ),
          if (issue.isNewPatient) ...<Widget>[
            const SizedBox(height: AppSizes.s12),
            Text(
              SyncStrings.sheetNewPatientNote.tr(),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          ],
          if (waitingForLicence) ...<Widget>[
            const SizedBox(height: AppSizes.s12),
            Text(
              SyncStrings.retryNeedsLicence.tr(),
              key: const ValueKey<String>('issue_licence_hint'),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          ],
          if (!widget.canDiscard) ...<Widget>[
            const SizedBox(height: AppSizes.s12),
            Text(
              SyncStrings.sheetOnlyOwner.tr(),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
          ],
          if (failure != null && !reasonMissing) ...<Widget>[
            const SizedBox(height: AppSizes.s16),
            AppStatusChip(
              key: const ValueKey<String>('issue_failure'),
              label: failure.messageKey.tr(),
              tone: failure is NeedsInternetFailure ? AppTone.info : AppTone.danger,
              icon: AppIcons.info,
            ),
          ],
          if (_discarding) ...<Widget>[
            const SizedBox(height: AppSizes.s20),
            AppTextField(
              key: const ValueKey<String>('discard_reason'),
              controller: _reason,
              label: SyncStrings.discardReasonLabel.tr(),
              help: SyncStrings.discardReasonHelp.tr(),
              autofocus: true,
              errorText: reasonMissing ? failure.messageKey.tr() : null,
            ),
          ],
        ],
      ),
    );
  }
}
