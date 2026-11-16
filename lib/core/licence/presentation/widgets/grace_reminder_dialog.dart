import 'package:dartz/dartz.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/domain/reminder_rule.dart';
import 'package:synapse/core/licence/domain/usecases/check_reminder.dart';
import 'package:synapse/core/licence/domain/usecases/mark_reminded.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/licence_text.dart';
import 'package:synapse/core/licence/presentation/renewal_sheet.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';

/// Shows the "licence is ending" reminder once per clinic day, right after a manager unlocks
/// (FR-014). It never blocks work: both buttons close it, and a failure to read or save the
/// note only means the reminder is skipped.
class GraceReminderListener extends StatelessWidget {
  const GraceReminderListener({
    required this.check,
    required this.mark,
    required this.today,
    required this.child,
    super.key,
  });

  final MainUsecase<bool, CheckReminderParams> check;
  final MainUsecase<Unit, MarkRemindedParams> mark;

  /// The clinic day now, from the trusted clock.
  final DateTime Function() today;
  final Widget child;

  Future<void> _maybeShow(BuildContext context, CurrentMember member) async {
    final LicenceView view = context.read<LicenceCubit>().state;
    final bool canManage = member.can(Permission.settingsClinic);
    final DateTime day = today();
    final Either<Failure, bool> due = await check(
      params: CheckReminderParams(
        memberId: member.memberId,
        view: view,
        canManageClinic: canManage,
        today: day,
      ),
    );
    if (!context.mounted || !due.getOrElse(() => false)) {
      return;
    }
    final bool renew =
        await showDialog<bool>(
          context: context,
          builder: (BuildContext _) => GraceReminderDialog(view: view),
        ) ??
        false;
    await mark(
      params: MarkRemindedParams(memberId: member.memberId, today: day),
    );
    if (renew && context.mounted) {
      await showRenewalSheet(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<SessionBloc, SessionState>(
      listenWhen: (SessionState a, SessionState b) =>
          b is SessionUnlocked &&
          !b.roleChanged &&
          (a is! SessionUnlocked || a.member.memberId != b.member.memberId),
      listener: (BuildContext context, SessionState s) {
        if (s is SessionUnlocked) {
          _maybeShow(context, s.member);
        }
      },
      child: child,
    );
  }
}

class GraceReminderDialog extends StatelessWidget {
  const GraceReminderDialog({required this.view, super.key});

  final LicenceView view;

  @override
  Widget build(BuildContext context) {
    final DateTime? until = ReminderRule.until(view);
    final int? left = view.daysLeft;
    final String untilText = until == null ? '' : licenceDate(context, until);
    return AppDialog(
      title: LicenceStrings.reminderTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(LicenceStrings.reminderBody.tr(args: <String>[untilText])),
          if (left != null && left > 0) ...<Widget>[
            const SizedBox(height: AppSizes.s8),
            Text(LicenceStrings.reminderLeft.tr(args: <String>[licenceDays(left)])),
          ],
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: LicenceStrings.reminderLater.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          label: LicenceStrings.reminderRenew.tr(),
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
