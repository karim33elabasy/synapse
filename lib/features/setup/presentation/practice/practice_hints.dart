import 'dart:async';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/setup/presentation/practice/practice_launcher.dart';

/// The practice run's guide, docked at the end side of every screen while practising: six fixed
/// steps (register, book, check in, call, record the visit, collect). A step's Next is enabled once
/// its data exists on the practice copy; any step can be skipped. The guided steps engine of slice
/// 013 replaces these fixed steps later.
class PracticeHints extends StatefulWidget {
  const PracticeHints({required this.child, this.watchUsecase, super.key});

  final WatchPracticeCountsUsecase? watchUsecase;
  final Widget child;

  static final List<(String, String)> steps = <(String, String)>[
    (SetupStrings.practiceStepRegister, SetupStrings.practiceStepRegisterHint),
    (SetupStrings.practiceStepBook, SetupStrings.practiceStepBookHint),
    (SetupStrings.practiceStepCheckIn, SetupStrings.practiceStepCheckInHint),
    (SetupStrings.practiceStepCall, SetupStrings.practiceStepCallHint),
    (SetupStrings.practiceStepVisit, SetupStrings.practiceStepVisitHint),
    (SetupStrings.practiceStepCollect, SetupStrings.practiceStepCollectHint),
  ];

  @override
  State<PracticeHints> createState() => _PracticeHintsState();
}

class _PracticeHintsState extends State<PracticeHints> {
  StreamSubscription<Either<Failure, PracticeCounts>>? _sub;
  PracticeCounts? _start;
  PracticeCounts _now = const PracticeCounts();
  int _step = 0;
  bool _hidden = false;

  @override
  void initState() {
    super.initState();
    if (PracticeSandbox.active.value) {
      _sub = widget.watchUsecase?.call(params: const NoParams()).listen((Either<Failure, PracticeCounts> r) {
        r.fold((_) {}, (PracticeCounts c) {
          if (mounted) {
            setState(() {
              _start ??= c;
              _now = c;
            });
          }
        });
      });
    }
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  bool _done(int i) {
    final PracticeCounts? s = _start;
    return s != null && _now.values[i] > s.values[i];
  }

  @override
  Widget build(BuildContext context) {
    if (!PracticeSandbox.active.value || widget.watchUsecase == null) {
      return widget.child;
    }
    return Stack(
      children: <Widget>[
        Positioned.fill(child: widget.child),
        PositionedDirectional(
          end: AppSizes.s16,
          bottom: AppSizes.s16,
          child: _hidden ? _reopen(context) : ConstrainedBox(constraints: const BoxConstraints(maxWidth: 340), child: _card(context)),
        ),
      ],
    );
  }

  Widget _reopen(BuildContext context) => AppButton(
    key: const ValueKey<String>('practice_hints_show'),
    label: SetupStrings.practiceShowSteps.tr(),
    icon: AppIcons.hint,
    onPressed: () => setState(() => _hidden = false),
  );

  Widget _card(BuildContext context) {
    final AppColors c = context.colors;
    final bool finished = _step >= PracticeHints.steps.length;
    return AppCard(
      key: const ValueKey<String>('practice_hints'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  finished
                      ? SetupStrings.practiceWellDone.tr()
                      : SetupStrings.practiceStepOf.tr(args: <String>['${_step + 1}', '${PracticeHints.steps.length}']),
                  style: context.type.caption.copyWith(color: c.textSecondary),
                ),
              ),
              AppButton(
                label: SetupStrings.practiceHideSteps.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _hidden = true),
              ),
            ],
          ),
          if (finished) ...<Widget>[
            Text(SetupStrings.practiceWellDoneBody.tr(), style: context.type.body.copyWith(color: c.textPrimary)),
            AppButton(
              key: const ValueKey<String>('practice_start_real'),
              label: SetupStrings.startForReal.tr(),
              icon: AppIcons.check,
              onPressed: () => unawaited(PracticeLauncher.startForReal()),
            ),
            AppButton(
              label: SetupStrings.practiceAgain.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () => setState(() {
                _step = 0;
                _start = _now;
              }),
            ),
          ] else ...<Widget>[
            Text(
              PracticeHints.steps[_step].$1.tr(),
              style: context.type.bodyStrong.copyWith(color: c.textPrimary),
            ),
            Text(
              PracticeHints.steps[_step].$2.tr(),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
            Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                AppButton(
                  key: const ValueKey<String>('practice_next'),
                  label: SetupStrings.wizNext.tr(),
                  icon: AppIcons.next(context),
                  onPressed: _done(_step) ? () => setState(() => _step++) : null,
                ),
                AppButton(
                  key: const ValueKey<String>('practice_skip'),
                  label: SetupStrings.practiceSkipStep.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: () => setState(() => _step++),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
