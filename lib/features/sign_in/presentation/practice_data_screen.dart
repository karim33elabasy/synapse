import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/sign_in/presentation/manager/register_pc_cubit.dart';
import 'package:synapse/features/sign_in/presentation/register_args.dart';
import 'package:synapse/features/sign_in/presentation/widgets/failure_banner.dart';
import 'package:synapse/features/sign_in/presentation/widgets/welcome_frame.dart';

/// One-time notice before registration: patients made on this PC before now were practice
/// data and are removed. Shown only when there is any.
class PracticeDataScreen extends StatelessWidget {
  const PracticeDataScreen({required this.args, super.key});

  final RegisterArgs args;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocConsumer<RegisterPcCubit, RegisterPcState>(
      listener: (BuildContext context, RegisterPcState state) {
        if (state is RegisterPcDone) {
          context.go(AppRoutes.root);
        }
      },
      builder: (BuildContext context, RegisterPcState state) {
        final bool busy = state is RegisterPcBusy;
        final Failure? failure = state is RegisterPcReady ? state.failure : null;
        return WelcomeFrame(
          title: DevicesStrings.practiceTitle.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (failure != null) ...<Widget>[
                FailureBanner(failure: failure),
                const SizedBox(height: AppSizes.s16),
              ],
              AppBanner(
                message: DevicesStrings.practiceBody.tr(),
                icon: AppIcons.warning,
                fg: c.warning,
                bg: c.warningSoft,
              ),
              const SizedBox(height: AppSizes.s20),
              AppButton(
                key: const ValueKey<String>('practice_confirm'),
                label: DevicesStrings.practiceConfirm.tr(),
                variant: AppButtonVariant.danger,
                size: AppButtonSize.lg,
                expand: true,
                isLoading: busy,
                autofocus: true,
                onPressed: () => context.read<RegisterPcCubit>().register(
                  memberId: args.memberId,
                  branchId: args.branchId,
                  name: args.name,
                ),
              ),
              const SizedBox(height: AppSizes.s8),
              AppButton(
                label: DevicesStrings.practiceBack.tr(),
                variant: AppButtonVariant.ghost,
                expand: true,
                onPressed: busy
                    ? null
                    : () => context.go(AppRoutes.registerPc, extra: args.memberId),
              ),
            ],
          ),
        );
      },
    );
  }
}
