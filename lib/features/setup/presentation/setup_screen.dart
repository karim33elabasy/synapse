import 'dart:async';

import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';

class SetupCubit extends StreamCubit<SetupStatus> {
  SetupCubit({required this.watchUsecase, required this.dismissUsecase});

  final WatchSetupStatusUsecase watchUsecase;
  final SetSetupDismissedUsecase dismissUsecase;

  void watch() => listenTo(watchUsecase(params: const NoParams()));

  Future<Either<Failure, Unit>> dismiss() => dismissUsecase(params: true);

  Future<Either<Failure, Unit>> reopen() => dismissUsecase(params: false);
}

/// The setup guide (first run): each step with its live state and a button to the right screen.
class SetupScreen extends StatelessWidget {
  const SetupScreen({super.key});

  static (String, String, String?) _texts(SetupStep s) => switch (s) {
    SetupStep.region => (
      SetupStrings.regionTitle,
      SetupStrings.regionBody,
      AppRoutes.clinicSettings,
    ),
    SetupStep.services => (
      SetupStrings.servicesTitle,
      SetupStrings.servicesBody,
      AppRoutes.catalog,
    ),
    SetupStep.prices => (SetupStrings.pricesTitle, SetupStrings.pricesBody, AppRoutes.catalog),
    SetupStep.doctors => (SetupStrings.doctorsTitle, SetupStrings.doctorsBody, AppRoutes.doctors),
    SetupStep.hours => (SetupStrings.hoursTitle, SetupStrings.hoursBody, AppRoutes.doctors),
    SetupStep.staff => (SetupStrings.staffTitle, SetupStrings.staffBody, AppRoutes.staff),
    SetupStep.money => (SetupStrings.moneyTitle, SetupStrings.moneyBody, AppRoutes.moneySettings),
    SetupStep.firstBooking => (SetupStrings.bookingTitle, SetupStrings.bookingBody, null),
  };

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SetupCubit, StreamState<SetupStatus>>(
      builder: (BuildContext context, StreamState<SetupStatus> state) {
        if (state is! SuccessStreamState<SetupStatus>) {
          return const AppSkeleton(rows: 5);
        }
        final SetupStatus s = state.data;
        final int total = SetupStep.values.length;
        return ListView(
          children: <Widget>[
            AppPageHeader(
              title: SetupStrings.title.tr(),
              subtitle: SetupStrings.intro.tr(),
              // The guide stays until the owner says the setup is finished; after that it can be
              // brought back from here (opened from Settings).
              primaryAction: s.dismissed
                  ? AppButton(
                      key: const ValueKey<String>('setup_remind'),
                      label: SetupStrings.remindAgain.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(context.read<SetupCubit>().reopen()),
                    )
                  : AppButton(
                      key: const ValueKey<String>('setup_finish'),
                      label: SetupStrings.finish.tr(),
                      variant: s.complete ? AppButtonVariant.primary : AppButtonVariant.ghost,
                      onPressed: () async {
                        final GoRouter router = GoRouter.of(context);
                        await context.read<SetupCubit>().dismiss();
                        router.go(AppRoutes.root);
                      },
                    ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.formMax + 160),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s12,
                children: <Widget>[
                  _Progress(done: s.doneCount, total: total),
                  if (s.complete)
                    AppStatusChip(label: SetupStrings.allDone.tr(), tone: AppTone.success),
                  for (int i = 0; i < total; i++) _step(context, s, SetupStep.values[i], i + 1),
                  Text(
                    (s.dismissed ? SetupStrings.finishedNote : SetupStrings.finishHint).tr(),
                    style: context.type.caption,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _step(BuildContext context, SetupStatus s, SetupStep step, int n) {
    final AppColors c = context.colors;
    final bool done = s.isDone(step);
    final (String title, String body, String? route) = _texts(step);
    final String bodyText = switch (step) {
      SetupStep.prices => body.tr(args: <String>['${s.unpriced}']),
      SetupStep.hours => body.tr(args: <String>['${s.doctorsWithoutHours}']),
      _ => body.tr(),
    };
    return AppCard(
      key: ValueKey<String>('setup_step_${step.name}'),
      child: Row(
        spacing: AppSizes.s16,
        children: <Widget>[
          Container(
            width: AppSizes.s32,
            height: AppSizes.s32,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: done ? c.successSoft : c.surfaceSunken,
              shape: BoxShape.circle,
            ),
            child: done
                ? Icon(AppIcons.check, size: 18, color: c.success)
                : Text(n.toString(), style: context.type.bodyStrong),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s4,
              children: <Widget>[
                Wrap(
                  spacing: AppSizes.s8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Text(title.tr(), style: context.type.subtitle),
                    AppStatusChip(
                      label:
                          (done
                                  ? SetupStrings.done
                                  : step == SetupStep.staff
                                  ? SetupStrings.optional
                                  : SetupStrings.toDo)
                              .tr(),
                      tone: done ? AppTone.success : AppTone.neutral,
                    ),
                  ],
                ),
                Text(bodyText, style: context.type.body.copyWith(color: c.textSecondary)),
              ],
            ),
          ),
          AppButton(
            key: ValueKey<String>('setup_open_${step.name}'),
            label: SetupStrings.open.tr(),
            variant: done ? AppButtonVariant.ghost : AppButtonVariant.secondary,
            onPressed: () => route == null ? unawaited(openBookSheet(context)) : context.go(route),
          ),
        ],
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(
          SetupStrings.progress.tr(args: <String>['$done', '$total']),
          style: context.type.bodyStrong,
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppSizes.r6),
          child: SizedBox(
            height: AppSizes.s8,
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: done,
                  child: ColoredBox(color: c.success),
                ),
                Expanded(
                  flex: total - done,
                  child: ColoredBox(color: c.surfaceSunken),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
