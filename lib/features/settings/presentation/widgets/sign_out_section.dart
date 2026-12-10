import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/settings/presentation/manager/sign_out_cubit.dart';

/// "Sign out of this PC": removes the person from the lock screen. Refused, with the number of
/// waiting changes, while any of their changes has not reached the clinic (FR-014).
class SignOutSection extends StatelessWidget {
  const SignOutSection({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SignOutCubit, SignOutState>(
      builder: (BuildContext context, SignOutState state) {
        final Failure? failure = state is SignOutIdle ? state.failure : null;
        final AppColors c = context.colors;
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: AppSizes.s20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (failure is WaitingChangesFailure) ...<Widget>[
                AppBanner(
                  key: const ValueKey<String>('sign_out_refused'),
                  message: trCounted(failure.messageKey, <String>['${failure.count}']),
                  icon: AppIcons.info,
                  fg: c.info,
                  bg: c.infoSoft,
                ),
                const SizedBox(height: AppSizes.s12),
              ] else if (failure != null) ...<Widget>[
                AppBanner(
                  message: failure.messageKey.tr(),
                  icon: AppIcons.warning,
                  fg: c.warning,
                  bg: c.warningSoft,
                ),
                const SizedBox(height: AppSizes.s12),
              ],
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: AppButton(
                  key: const ValueKey<String>('sign_out_button'),
                  label: DevicesStrings.thisPcSignOut.tr(),
                  variant: AppButtonVariant.secondary,
                  isLoading: state is SignOutBusy,
                  onPressed: () async {
                    final SignOutCubit cubit = context.read<SignOutCubit>();
                    final bool yes = await showAppConfirm(
                      context,
                      title: DevicesStrings.thisPcSignOutTitle.tr(),
                      body: DevicesStrings.thisPcSignOutBody.tr(),
                      confirmLabel: DevicesStrings.thisPcSignOutConfirm.tr(),
                      cancelLabel: DevicesStrings.thisPcSignOutCancel.tr(),
                      danger: true,
                    );
                    if (yes) {
                      await cubit.signOut();
                    }
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
