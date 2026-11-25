import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/presentation/practice/practice_launcher.dart';
import 'package:synapse/features/setup/presentation/setup_screen.dart';
import 'package:synapse/features/setup/presentation/setup_texts.dart';

/// Page 9: what is set up (with "Change"), what is still missing (with "Go"), pages left for the
/// owner, then "Practice with a pretend patient" and "Start for real".
class ReadyPage extends StatelessWidget {
  const ReadyPage({required this.status, required this.access, required this.onGoTo, super.key});

  final SetupStatus status;
  final SetupAccess access;
  final ValueChanged<SetupPage> onGoTo;

  Future<void> _finish(BuildContext context) async {
    if (PracticeSandbox.active.value) {
      await PracticeLauncher.startForReal();
      return;
    }
    final GoRouter router = GoRouter.of(context);
    final Either<Failure, Unit> r = await context.read<SetupCubit>().finish();
    if (!context.mounted) {
      return;
    }
    r.fold(
      (Failure f) => AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger),
      (_) => router.go(AppRoutes.desk),
    );
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<SetupPage> pages = access.pages;
    final bool ready = status.missing(pages).isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        if (!status.reviewMode)
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: HairlineHero(kind: HairlineFigureKind.terrain, width: 200),
          ),
        Text(
          SetupStrings.finishSummary.tr(),
          style: context.type.subtitle.copyWith(color: c.textPrimary),
        ),
        for (final SetupPage p in pages)
          if (p != SetupPage.finish) _SummaryRow(page: p, status: status, onGoTo: () => onGoTo(p)),
        for (final SetupPage p in access.hidden) _HiddenRow(page: p),
        if (status.deskMembers == 0)
          AppAlertStrip(
            key: const ValueKey<String>('setup_desk_warning'),
            tone: AppAlertTone.warning,
            message: SetupStrings.deskWarning.tr(args: <String>[frontNounKey(status.kind).tr()]),
          ),
        const SizedBox(height: AppSizes.s4),
        if (!status.reviewMode) ...<Widget>[
          Text(
            (ready ? SetupStrings.readyStartTitle : SetupStrings.readyAlmostTitle).tr(),
            style: context.type.subtitle.copyWith(color: c.textPrimary),
          ),
          Text(
            SetupStrings.readyStartBody.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            children: <Widget>[
              if (!PracticeSandbox.active.value)
                AppButton(
                  key: const ValueKey<String>('setup_practice'),
                  label: SetupStrings.practiceStart.tr(),
                  icon: AppIcons.play,
                  onPressed: () => unawaited(PracticeLauncher.start(context)),
                ),
              AppButton(
                key: const ValueKey<String>('setup_start_real'),
                label: SetupStrings.startForReal.tr(),
                variant: AppButtonVariant.secondary,
                icon: AppIcons.check,
                onPressed: () => unawaited(_finish(context)),
              ),
            ],
          ),
        ] else
          AppButton(
            key: const ValueKey<String>('setup_open_desk'),
            label: SetupStrings.finishDesk.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => context.go(AppRoutes.desk),
          ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.page, required this.status, required this.onGoTo});

  final SetupPage page;
  final SetupStatus status;
  final VoidCallback onGoTo;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool done = status.isPageDone(page);
    final bool optional = !page.required;
    return Row(
      key: ValueKey<String>('setup_summary_${page.wire}'),
      spacing: AppSizes.s12,
      children: <Widget>[
        Icon(
          done ? AppIcons.checkCircle : (optional ? AppIcons.info : AppIcons.warning),
          size: AppSizes.iconDesktop,
          color: done ? c.success : (optional ? c.textMuted : c.warning),
        ),
        Expanded(
          child: Text(
            SetupPageTexts.of(page).name.tr(),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
        ),
        AppStatusChip(
          label:
              (done
                      ? SetupStrings.done
                      : (optional ? SetupStrings.wizOptionalTag : SetupStrings.wizMissingTag))
                  .tr(),
          tone: done ? AppTone.success : (optional ? AppTone.neutral : AppTone.warning),
        ),
        AppButton(
          key: ValueKey<String>('setup_fix_${page.wire}'),
          label: (done ? SetupStrings.finishChange : SetupStrings.finishComplete).tr(),
          variant: done || optional ? AppButtonVariant.ghost : AppButtonVariant.soft,
          onPressed: onGoTo,
        ),
      ],
    );
  }
}

/// A page this member may not change: left for the owner (or someone with permission).
class _HiddenRow extends StatelessWidget {
  const _HiddenRow({required this.page});

  final SetupPage page;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Row(
      key: ValueKey<String>('setup_hidden_${page.wire}'),
      spacing: AppSizes.s12,
      children: <Widget>[
        Icon(AppIcons.lock, size: AppSizes.iconDesktop, color: c.textMuted),
        Expanded(
          child: Text(
            SetupPageTexts.of(page).name.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
        ),
        AppStatusChip(label: SetupStrings.ownerToFinish.tr(), tone: AppTone.neutral),
      ],
    );
  }
}
