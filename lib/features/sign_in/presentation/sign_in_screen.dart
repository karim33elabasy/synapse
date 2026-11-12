import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/sign_in/presentation/manager/sign_in_cubit.dart';
import 'package:synapse/features/sign_in/presentation/widgets/credentials_form.dart';
import 'package:synapse/features/sign_in/presentation/widgets/welcome_frame.dart';

/// The only screen an unregistered PC shows first: sign in with a sign-in name and password.
class SignInScreen extends StatelessWidget {
  const SignInScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SignInCubit, SignInState>(
      listener: (BuildContext context, SignInState state) {
        if (state is SignInOwner) {
          context.go(AppRoutes.registerPc, extra: state.member.id);
        }
      },
      builder: (BuildContext context, SignInState state) {
        if (state is SignInNotOwner) {
          return WelcomeFrame(
            title: AuthStrings.welcomeTitle.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                AppBanner(
                  message: DevicesStrings.ownerMustRegister.tr(),
                  icon: AppIcons.info,
                  fg: context.colors.info,
                  bg: context.colors.infoSoft,
                ),
                const SizedBox(height: AppSizes.s16),
                AppButton(
                  label: AuthStrings.signIn.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: context.read<SignInCubit>().reset,
                ),
              ],
            ),
          );
        }
        return WelcomeFrame(
          title: AuthStrings.welcomeTitle.tr(),
          intro: AuthStrings.welcomeIntro.tr(),
          child: CredentialsForm(
            busy: state is SignInBusy || state is SignInOwner,
            failure: state is SignInIdle ? state.failure : null,
            footer: AuthStrings.welcomeInternetOnce.tr(),
            onSubmit: (String name, String password) =>
                context.read<SignInCubit>().submit(signInName: name, password: password),
          ),
        );
      },
    );
  }
}
