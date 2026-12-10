import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/sync/data/clinic_watch.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/sign_in/presentation/manager/sign_in_cubit.dart';
import 'package:synapse/features/sign_in/presentation/widgets/credentials_form.dart';
import 'package:synapse/features/sign_in/presentation/widgets/welcome_frame.dart';

/// The only screen an unregistered PC shows first: sign in with a sign-in name and password.
///
/// When this PC was wiped because its clinic was deleted, [closedNotice] says so above the form
/// until the PC is set up again.
class SignInScreen extends StatelessWidget {
  const SignInScreen({this.closedNotice, super.key});

  final ClinicClosedNotice? closedNotice;

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SignInCubit, SignInState>(
      listener: (BuildContext context, SignInState state) {
        if (state is SignInOwner) {
          closedNotice?.clear();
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
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (closedNotice != null) _ClinicClosedBanner(notice: closedNotice!),
              CredentialsForm(
                busy: state is SignInBusy || state is SignInOwner,
                failure: state is SignInIdle ? state.failure : null,
                footer: AuthStrings.welcomeInternetOnce.tr(),
                onSubmit: (String name, String password) =>
                    context.read<SignInCubit>().submit(signInName: name, password: password),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "This clinic was closed": shown after the PC was wiped because its clinic was deleted.
class _ClinicClosedBanner extends StatelessWidget {
  const _ClinicClosedBanner({required this.notice});

  final ClinicClosedNotice notice;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: notice.clinic,
      builder: (BuildContext context, String? clinic, Widget? _) {
        if (clinic == null) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(bottom: AppSizes.s16),
          child: AppBanner(
            message: notice.webOff
                ? DevicesStrings.webOffNotice.tr(args: <String>[clinic])
                : notice.pcRemoved
                ? DevicesStrings.pcRemovedNotice.tr(args: <String>[clinic])
                : clinic.isEmpty
                ? AuthStrings.clinicClosed.tr()
                : AuthStrings.clinicClosedNamed.tr(namedArgs: <String, String>{'clinic': clinic}),
            icon: AppIcons.info,
            fg: context.colors.warning,
            bg: context.colors.warningSoft,
          ),
        );
      },
    );
  }
}
