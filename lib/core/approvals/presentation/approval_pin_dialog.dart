import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/approvals/domain/entities/approver.dart';
import 'package:synapse/core/approvals/domain/params/approval_params.dart';
import 'package:synapse/core/approvals/domain/usecases/approvals_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_pin_field.dart';
import 'package:synapse/core/widgets/app_select.dart';

/// Asks a manager to approve a pending request on this PC with their PIN.
/// Returns true when approved. Does nothing (returns false) when the clinic's mode is
/// remote-only, so call sites can show the button only when [pinAllowed] is true.
bool pinAllowed(ApprovalPolicy policy) => policy.mode != ApprovalMode.remoteOnly;

Future<bool> showApprovalPinDialog(
  BuildContext context, {
  required Approval approval,
  required String summary,
  required ListApproversUsecase listApprovers,
  required ApproveWithPinUsecase approveWithPin,
  required ApprovalPolicy policy,
  List<Approval> others = const <Approval>[],
}) async {
  if (!pinAllowed(policy)) return false;
  final bool? ok = await showDialog<bool>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext _) => ApprovalPinDialog(
      approval: approval,
      others: others,
      summary: summary,
      listApprovers: listApprovers,
      approveWithPin: approveWithPin,
    ),
  );
  return ok ?? false;
}

class ApprovalPinDialog extends StatefulWidget {
  const ApprovalPinDialog({
    required this.approval,
    required this.summary,
    required this.listApprovers,
    required this.approveWithPin,
    this.others = const <Approval>[],
    super.key,
  });

  final Approval approval;

  /// More requests of the same action (one per payment or bill), approved with the same PIN once
  /// [approval] is.
  final List<Approval> others;
  final String summary;
  final ListApproversUsecase listApprovers;
  final ApproveWithPinUsecase approveWithPin;

  @override
  State<ApprovalPinDialog> createState() => _ApprovalPinDialogState();
}

class _ApprovalPinDialogState extends State<ApprovalPinDialog> {
  List<Approver> _approvers = const <Approver>[];
  bool _loading = true;
  Approver? _picked;
  String _pin = '';
  String? _error;
  bool _blocked = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final result = await widget.listApprovers(params: const NoParams());
    if (!mounted) return;
    setState(() {
      _loading = false;
      result.fold((Failure f) => _error = ApprovalStrings.approvalsErrGeneric.tr(), (
        List<Approver> list,
      ) {
        _approvers = list.where((Approver a) => a.id != widget.approval.requestedBy).toList();
        if (_approvers.length == 1) _picked = _approvers.first;
      });
    });
  }

  Future<void> _submit() async {
    final Approver? who = _picked;
    if (who == null || _pin.length < 4 || _busy || _blocked) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    var result = await widget.approveWithPin(
      params: ApproveWithPinParams(approvalId: widget.approval.id, approverId: who.id, pin: _pin),
    );
    for (final Approval o in widget.others) {
      if (result.isLeft()) break;
      result = await widget.approveWithPin(
        params: ApproveWithPinParams(approvalId: o.id, approverId: who.id, pin: _pin),
      );
    }
    if (!mounted) return;
    result.fold(
      (Failure f) => setState(() {
        _busy = false;
        _pin = '';
        if (f is WrongPinFailure) {
          _error = ApprovalStrings.approvalsWrongPin.counted(f.triesLeft);
        } else if (f is PinBlockedFailure) {
          _blocked = true;
          _error = ApprovalStrings.approvalsPinLocked.tr(args: <String>[who.name]);
        } else if (f is NotAllowedFailure) {
          _error = ApprovalStrings.approvalsErrLimit.tr();
        } else {
          _error = ApprovalStrings.approvalsErrGeneric.tr();
        }
      }),
      (_) => Navigator.of(context).pop(true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool canSubmit = _picked != null && _pin.length >= 4 && !_busy && !_blocked;
    return AppDialog(
      title: ApprovalStrings.approvalsApproveHere.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(widget.summary),
          const SizedBox(height: AppSizes.s4),
          Text('${ApprovalStrings.approvalsReason.tr()}: ${widget.approval.reason}'),
          const SizedBox(height: AppSizes.s16),
          if (_loading)
            Text(ApprovalStrings.approvalsLoading.tr())
          else ...<Widget>[
            AppSelect<Approver>(
              label: ApprovalStrings.approvalsManager.tr(),
              placeholder: ApprovalStrings.approvalsManager.tr(),
              items: _approvers,
              labelOf: (Approver a) => a.name,
              value: _picked,
              onChanged: (Approver a) => setState(() {
                // The PIN lock is per approver: another manager may still try.
                _picked = a;
                _blocked = false;
                _error = null;
                _pin = '';
              }),
            ),
            const SizedBox(height: AppSizes.s16),
            AppPinField(
              value: _pin,
              blocked: _blocked,
              enabled: !_busy,
              errorText: _error,
              semanticLabel: ApprovalStrings.approvalsPin.tr(),
              onChanged: (String v) => setState(() => _pin = v),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: ApprovalStrings.approvalsApprove.tr(),
          isLoading: _busy,
          onPressed: canSubmit ? _submit : null,
        ),
      ],
    );
  }
}
