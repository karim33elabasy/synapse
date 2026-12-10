import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/sync_strings.dart';
import 'package:synapse/core/sync/domain/entities/sync_issue_entity.dart';
import 'package:synapse/core/sync/domain/usecases/sync_usecases.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/sync_issues/presentation/issue_sheet.dart';
import 'package:synapse/features/sync_issues/presentation/issue_text.dart';
import 'package:synapse/features/sync_issues/presentation/manager/issue_action_cubit.dart';

/// "Not saved to the server: the reason" on the record itself (QA round D, F26). A change made on this PC that the
/// clinic's server refused stays here, so the record looks saved; this banner says it is not, why, and offers Retry
/// and (details, where the person may set it aside) Discard, without a trip to Needs attention.
///
/// Shows the parked changes that wrote one of [recordIds] or that are about the patient [patientCode].
class RecordNotSaved extends StatefulWidget {
  const RecordNotSaved({this.recordIds = const <String>{}, this.patientCode, super.key});

  final Set<String> recordIds;
  final String? patientCode;

  @override
  State<RecordNotSaved> createState() => _RecordNotSavedState();
}

class _RecordNotSavedState extends State<RecordNotSaved> {
  StreamSubscription<Either<Failure, List<SyncIssueEntity>>>? _sub;
  List<SyncIssueEntity> _issues = const <SyncIssueEntity>[];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Plain widget tests do not register the app's services: nothing is parked there.
    if (!getIt.isRegistered<WatchSyncIssuesUsecase>()) {
      return;
    }
    _sub = getIt<WatchSyncIssuesUsecase>()(params: const NoParams())
        .listen((Either<Failure, List<SyncIssueEntity>> r) {
          if (!mounted) {
            return;
          }
          r.fold(
            (Failure _) {},
            (List<SyncIssueEntity> all) => setState(() => _issues = all.where(_mine).toList()),
          );
        });
  }

  bool _mine(SyncIssueEntity i) {
    final String? code = widget.patientCode;
    if (code != null && code.isNotEmpty && i.patientCode == code) {
      return true;
    }
    return i.changes.any((SyncIssueChange c) => widget.recordIds.contains(c.recordId));
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  IssueActionCubit _cubit(List<String> ids) => IssueActionCubit(
    retryUsecase: getIt(),
    discardUsecase: getIt(),
    dismissUsecase: getIt<DismissSyncIssuesUsecase>(),
    issueIds: ids,
    memberId: getIt<CurrentIdentity>().memberId,
  );

  bool _canDiscard(BuildContext context) {
    try {
      final SessionState s = context.read<SessionBloc>().state;
      return s is SessionUnlocked && s.member.can(Permission.syncDiscard);
    } on Object {
      return false;
    }
  }

  Future<void> _retry() async {
    setState(() => _busy = true);
    final IssueActionCubit cubit = _cubit(<String>[for (final SyncIssueEntity i in _issues) i.id]);
    await cubit.retry();
    final bool ok = cubit.state is IssueActionDone;
    await cubit.close();
    if (mounted) {
      setState(() => _busy = false);
      if (ok) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text(SyncStrings.retried.tr())));
      }
    }
  }

  Future<void> _details() {
    final SyncIssueGroup group = SyncIssueGroup(key: 'record', issues: _issues);
    return showIssueSheet(
      context,
      group: group,
      canDiscard: _canDiscard(context),
      createCubit: () => _cubit(group.ids),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_issues.isEmpty) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final SyncIssueEntity first = _issues.first;
    final String reason = IssueText.reason(first);
    final String message = _issues.length == 1
        ? SyncStrings.recordNotSaved.tr(args: <String>[reason])
        : SyncStrings.recordNotSavedMany.counted(
            _issues.length,
            args: <String>['${_issues.length}', reason],
          );
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: AppBanner(
        key: const ValueKey<String>('record_not_saved'),
        message: message,
        icon: AppIcons.warning,
        fg: c.danger,
        bg: c.dangerSoft,
        action: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            AppButton(
              key: const ValueKey<String>('record_not_saved_retry'),
              label: SyncStrings.retry.tr(),
              variant: AppButtonVariant.secondary,
              isLoading: _busy,
              onPressed: _busy ? null : _retry,
            ),
            const SizedBox(width: AppSizes.s8),
            AppButton(
              key: const ValueKey<String>('record_not_saved_details'),
              label: SyncStrings.recordDetails.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: _details,
            ),
          ],
        ),
      ),
    );
  }
}
