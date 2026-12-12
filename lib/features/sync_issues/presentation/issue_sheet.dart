import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/strings/counted.dart';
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
import 'package:synapse/features/sync_issues/presentation/issue_text.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';

/// Opens one refused change (or one group of identical ones) beside the list: what kind of record,
/// which one, what was done, who, when, why it was refused in plain words, the fields that were being
/// saved, what to do next, and the choices (try again; for an owner, dismiss it or set it aside).
Future<void> showIssueSheet(
  BuildContext context, {
  required SyncIssueGroup group,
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
                message: (switch (state.outcome) {
                  IssueOutcome.retried => SyncStrings.retried,
                  IssueOutcome.discarded => SyncStrings.discarded,
                  IssueOutcome.dismissed => SyncStrings.dismissed,
                }).tr(),
                tone: AppTone.success,
              );
            }
          },
          builder: (BuildContext context, IssueActionState state) => _IssueBody(
            group: group,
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
    required this.group,
    required this.canDiscard,
    required this.state,
    required this.onClose,
  });

  final SyncIssueGroup group;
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
    final SyncIssueEntity issue = widget.group.latest;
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
                key: const ValueKey<String>('issue_dismiss'),
                label: SyncStrings.sheetDismiss.tr(),
                icon: AppIcons.dismiss,
                variant: AppButtonVariant.ghost,
                onPressed: busy ? null : () => context.read<IssueActionCubit>().dismiss(),
              ),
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
          AppInfoRow(
            label: SyncStrings.sheetKind.tr(),
            value: SyncStrings.tableKey(issue.table).tr(),
          ),
          AppInfoRow(label: SyncStrings.sheetAction.tr(), value: SyncStrings.opKey(issue.op).tr()),
          if (widget.group.issues.length == 1 && IssueText.subject(context, issue).isNotEmpty)
            AppInfoRow(
              label: SyncStrings.sheetWhich.tr(),
              value: IssueText.subject(context, issue),
            ),
          if (widget.group.count > 1)
            AppInfoRow(
              label: SyncStrings.sheetTimes.tr(),
              value: SyncStrings.countTimes.tr(args: <String>['${widget.group.count}']),
            ),
          AppInfoRow(
            label: SyncStrings.sheetWho.tr(),
            value: widget.group.memberNames.isEmpty
                ? IssueText.who(issue)
                : widget.group.memberNames.map(memberNameLabel).join(', '),
          ),
          AppInfoRow(
            label: widget.group.count > 1
                ? SyncStrings.sheetLatest.tr()
                : SyncStrings.sheetWhen.tr(),
            value: IssueText.when(context, widget.group.latestAt),
          ),
          AppInfoRow(label: SyncStrings.sheetWhy.tr(), value: IssueText.reason(issue)),
          AppInfoRow(
            label: SyncStrings.sheetCode.tr(),
            value: IssueText.code(issue),
            ltrValue: true,
          ),
          const SizedBox(height: AppSizes.s12),
          Text(
            SyncStrings.sheetNext.tr(),
            style: context.type.label.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: AppSizes.s4),
          Text(
            IssueText.next(issue),
            key: const ValueKey<String>('issue_next'),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSizes.s16),
          _Records(group: widget.group),
          if (issue.isNewPatient && widget.group.issues.length == 1) ...<Widget>[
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

/// The fields that were being saved, record by record (the first few records of a group).
class _Records extends StatelessWidget {
  const _Records({required this.group});

  final SyncIssueGroup group;

  static const int shownRecords = 10;
  static const int shownFields = 12;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<SyncIssueEntity> shown = group.issues.take(shownRecords).toList();
    final bool many = group.issues.length > 1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Text(
          many ? SyncStrings.sheetRecords.tr() : SyncStrings.sheetFields.tr(),
          style: context.type.label.copyWith(color: c.textSecondary),
        ),
        for (final SyncIssueEntity i in shown)
          Column(
            key: ValueKey<String>('issue_record_${i.id}'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (many) ...<Widget>[
                Text(
                  <String>[
                    IssueText.subject(context, i),
                    IssueText.when(context, i.latestAt),
                  ].where((String t) => t.isNotEmpty).join(' · '),
                  style: context.type.body.copyWith(color: c.textPrimary),
                ),
              ],
              if (i.first == null || i.first!.fields.isEmpty)
                Text(
                  SyncStrings.sheetNoFields.tr(),
                  style: context.type.caption.copyWith(color: c.textMuted),
                )
              else
                for (final MapEntry<String, String> f in i.first!.fields.entries.take(shownFields))
                  Text.rich(
                    TextSpan(
                      children: <InlineSpan>[
                        TextSpan(
                          text: '${f.key}: ',
                          style: context.type.caption.copyWith(color: c.textMuted),
                        ),
                        TextSpan(
                          text: f.value,
                          style: context.type.caption.copyWith(color: c.textPrimary),
                        ),
                      ],
                    ),
                  ),
            ],
          ),
        if (group.issues.length > shownRecords)
          Text(
            SyncStrings.recordsCount.counted(group.issues.length),
            style: context.type.caption.copyWith(color: c.textMuted),
          ),
      ],
    );
  }
}
