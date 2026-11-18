import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/approvals/domain/params/approval_params.dart';
import 'package:synapse/core/approvals/domain/usecases/approvals_usecases.dart';
import 'package:synapse/core/approvals/presentation/approval_pin_dialog.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/approval_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';

/// "Ask for approval" (T043): what a money screen needs to turn a refused action into a request.
/// One instance per route; every call reads the current member and policy.
class ApprovalAsker {
  const ApprovalAsker({
    required this.request,
    required this.watchForEntity,
    required this.cancel,
    required this.listApprovers,
    required this.approveWithPin,
    required this.policy,
    required this.memberId,
  });

  final RequestApprovalUsecase request;
  final WatchApprovalsForEntityUsecase watchForEntity;
  final CancelApprovalUsecase cancel;
  final ListApproversUsecase listApprovers;
  final ApproveWithPinUsecase approveWithPin;
  final ApprovalPolicy Function() policy;
  final String? Function() memberId;

  /// This member's requests of [kind] on the row, newest first.
  Future<List<Approval>> mine(ApprovalKind kind, String entity, String entityId) async {
    final String? me = memberId();
    final Either<Failure, List<Approval>> r = await watchForEntity(
      params: WatchApprovalsForEntityParams(entity: entity, entityId: entityId),
    ).first;
    final List<Approval> all = r.getOrElse(() => const <Approval>[]);
    return all.where((Approval a) => a.kind == kind && a.requestedBy == me).toList()
      ..sort((Approval a, Approval b) => b.createdAt.compareTo(a.createdAt));
  }

  /// The id of an approved request of this member on the row, if any.
  Future<String?> approvedId(ApprovalKind kind, String entity, String entityId) async {
    for (final Approval a in await mine(kind, entity, entityId)) {
      if (a.status == ApprovalStatus.approved) {
        return a.id;
      }
    }
    return null;
  }

  /// Sends a request (or reuses a pending one) and offers a manager's PIN on this PC when the clinic
  /// allows it. Returns the approval id once approved; null when it was sent to wait or dropped.
  Future<String?> ask(
    BuildContext context, {
    required ApprovalKind kind,
    required String entity,
    required String entityId,
    required String branchId,
    required String summary,
    String reason = '',
    int? amountMinor,
    double? pct,
  }) async {
    final String? ready = await approvedId(kind, entity, entityId);
    if (ready != null || !context.mounted) {
      return ready;
    }
    final _Choice? choice = await showDialog<_Choice>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (BuildContext _) =>
          _AskDialog(summary: summary, reason: reason, pinAllowed: pinAllowed(policy())),
    );
    if (choice == null || !context.mounted) {
      return null;
    }
    Approval? pending = (await mine(
      kind,
      entity,
      entityId,
    )).where((Approval a) => a.isPending).firstOrNull;
    if (pending == null) {
      final Either<Failure, String> sent = await request(
        params: RequestApprovalParams(
          kind: kind,
          entity: entity,
          entityId: entityId,
          branchId: branchId,
          reason: choice.reason,
          amountMinor: amountMinor,
          pct: pct,
        ),
      );
      final String? id = sent.fold((_) => null, (String v) => v);
      if (id == null) {
        if (context.mounted) {
          AppToast.show(
            context,
            message: ApprovalStrings.approvalsErrGeneric.tr(),
            tone: AppTone.danger,
          );
        }
        return null;
      }
      pending = (await mine(kind, entity, entityId)).where((Approval a) => a.id == id).firstOrNull;
    }
    if (pending == null || !context.mounted) {
      return null;
    }
    if (!choice.here) {
      AppToast.show(context, message: ApprovalStrings.approvalsSendHint.tr(), tone: AppTone.info);
      return null;
    }
    final bool ok = await showApprovalPinDialog(
      context,
      approval: pending,
      summary: summary,
      listApprovers: listApprovers,
      approveWithPin: approveWithPin,
      policy: policy(),
    );
    return ok ? pending.id : null;
  }

  /// The approved request of this member for every item, by entity id; null while one is missing.
  Future<Map<String, String>?> approvedAll(List<ApprovalItem> items) async {
    final Map<String, String> out = <String, String>{};
    for (final ApprovalItem i in items) {
      final String? id = await approvedId(i.kind, i.entity, i.entityId);
      if (id == null) {
        return null;
      }
      out[i.entityId] = id;
    }
    return out;
  }

  /// Emits the approved ids (as [approvedAll]) each time the requests change and all are approved:
  /// the action then runs by itself, whoever approved it and wherever.
  Stream<Map<String, String>> watchApproved(List<ApprovalItem> items) {
    late final StreamController<Map<String, String>> c;
    final List<StreamSubscription<Object?>> subs = <StreamSubscription<Object?>>[];
    Future<void> check() async {
      final Map<String, String>? ids = await approvedAll(items);
      if (ids != null && !c.isClosed) {
        c.add(ids);
      }
    }

    c = StreamController<Map<String, String>>(
      onListen: () {
        for (final ApprovalItem i in items) {
          subs.add(
            watchForEntity(
              params: WatchApprovalsForEntityParams(entity: i.entity, entityId: i.entityId),
            ).listen((_) => unawaited(check())),
          );
        }
      },
      onCancel: () async {
        for (final StreamSubscription<Object?> s in subs) {
          await s.cancel();
        }
      },
    );
    return c.stream;
  }

  /// "Ask a manager" for one action that needs several approvals (a refund per payment, a void per
  /// bill): one reason, one request per item (a pending one is reused), and one manager's PIN on
  /// this PC for all of them when the clinic allows it.
  Future<AskAllResult> askAll(
    BuildContext context, {
    required List<ApprovalItem> items,
    required String branchId,
    required String summary,
    String reason = '',
  }) async {
    final Map<String, String>? ready = await approvedAll(items);
    if (ready != null) {
      return AskAllResult(AskOutcome.approved, ready);
    }
    if (!context.mounted) {
      return const AskAllResult(AskOutcome.dropped);
    }
    final _Choice? choice = await showDialog<_Choice>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (BuildContext _) =>
          _AskDialog(summary: summary, reason: reason, pinAllowed: pinAllowed(policy())),
    );
    if (choice == null) {
      return const AskAllResult(AskOutcome.dropped);
    }
    final List<Approval> pending = <Approval>[];
    for (final ApprovalItem i in items) {
      final List<Approval> mineNow = await mine(i.kind, i.entity, i.entityId);
      if (mineNow.any((Approval a) => a.status == ApprovalStatus.approved)) {
        continue;
      }
      Approval? p = mineNow.where((Approval a) => a.isPending).firstOrNull;
      if (p == null) {
        final Either<Failure, String> sent = await request(
          params: RequestApprovalParams(
            kind: i.kind,
            entity: i.entity,
            entityId: i.entityId,
            branchId: branchId,
            reason: choice.reason,
            amountMinor: i.amountMinor,
          ),
        );
        final String? id = sent.fold((_) => null, (String v) => v);
        p = id == null
            ? null
            : (await mine(
                i.kind,
                i.entity,
                i.entityId,
              )).where((Approval a) => a.id == id).firstOrNull;
      }
      if (p == null) {
        if (context.mounted) {
          AppToast.show(
            context,
            message: ApprovalStrings.approvalsErrGeneric.tr(),
            tone: AppTone.danger,
          );
        }
        return const AskAllResult(AskOutcome.dropped);
      }
      pending.add(p);
    }
    if (!context.mounted) {
      return const AskAllResult(AskOutcome.sent);
    }
    if (!choice.here || pending.isEmpty) {
      AppToast.show(context, message: ApprovalStrings.approvalsSendHint.tr(), tone: AppTone.info);
      return const AskAllResult(AskOutcome.sent);
    }
    final bool ok = await showApprovalPinDialog(
      context,
      approval: pending.first,
      others: pending.skip(1).toList(),
      summary: summary,
      listApprovers: listApprovers,
      approveWithPin: approveWithPin,
      policy: policy(),
    );
    final Map<String, String>? ids = ok ? await approvedAll(items) : null;
    return ids == null
        ? const AskAllResult(AskOutcome.sent)
        : AskAllResult(AskOutcome.approved, ids);
  }

  /// Closes a request as no longer needed (the bill changed). Errors are ignored: a decided
  /// request cannot be cancelled, and the server never lets a stale one cover a changed bill.
  Future<void> drop(String approvalId) async {
    await cancel(params: CancelApprovalParams(approvalId: approvalId));
  }
}

/// One approval an action needs ([ApprovalAsker.askAll]).
class ApprovalItem {
  const ApprovalItem({
    required this.kind,
    required this.entity,
    required this.entityId,
    this.amountMinor,
  });

  final ApprovalKind kind;
  final String entity;
  final String entityId;
  final int? amountMinor;
}

/// Approved now (the action runs), sent to wait for a manager, or dropped.
enum AskOutcome { approved, sent, dropped }

class AskAllResult {
  const AskAllResult(this.outcome, [this.ids = const <String, String>{}]);

  final AskOutcome outcome;

  /// The approved request ids by entity id ([AskOutcome.approved] only).
  final Map<String, String> ids;
}

class _Choice {
  const _Choice(this.reason, {required this.here});
  final String reason;
  final bool here;
}

class _AskDialog extends StatefulWidget {
  const _AskDialog({required this.summary, required this.reason, required this.pinAllowed});

  final String summary;
  final String reason;
  final bool pinAllowed;

  @override
  State<_AskDialog> createState() => _AskDialogState();
}

class _AskDialogState extends State<_AskDialog> {
  late final TextEditingController _c = TextEditingController(text: widget.reason);

  @override
  void initState() {
    super.initState();
    _c.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _done({required bool here}) =>
      Navigator.of(context).pop(_Choice(_c.text.trim(), here: here));

  @override
  Widget build(BuildContext context) {
    final int len = _c.text.trim().length;
    final bool ok = len >= 3 && len <= 200;
    return AppDialog(
      title: ApprovalStrings.approvalsNeedsManager.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(widget.summary),
          const SizedBox(height: AppSizes.s16),
          AppTextField(
            key: const ValueKey<String>('approval_reason'),
            controller: _c,
            label: ApprovalStrings.approvalsReason.tr(),
            hint: ApprovalStrings.approvalsReasonHint.tr(),
            maxLength: 200,
            autofocus: true,
          ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('approval_send'),
          label: ApprovalStrings.approvalsSendRequest.tr(),
          variant: widget.pinAllowed ? AppButtonVariant.secondary : AppButtonVariant.primary,
          onPressed: ok ? () => _done(here: false) : null,
        ),
        if (widget.pinAllowed)
          AppButton(
            key: const ValueKey<String>('approval_here'),
            label: ApprovalStrings.approvalsApproveHere.tr(),
            onPressed: ok ? () => _done(here: true) : null,
          ),
      ],
    );
  }
}
