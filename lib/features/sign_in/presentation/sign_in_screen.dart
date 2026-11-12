import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_password_field.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/sign_in/presentation/manager/sign_in_cubit.dart';
import 'package:synapse/features/sign_in/presentation/widgets/failure_banner.dart';
import 'package:synapse/features/sign_in/presentation/widgets/welcome_frame.dart';

/// The only screen an unregistered PC shows first: sign in with a sign-in name and password.
class SignInScreen extends StatefulWidget {
  const SignInScreen({super.key});

  @override
  State<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends State<SignInScreen> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _password = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _password.dispose();
    super.dispose();
  }

  /// What is still missing, in plain words; null when the form can be sent.
  String? get _missing {
    if (_name.text.trim().isEmpty) {
      return AuthStrings.welcomeNameRequired.tr();
    }
    if (_password.text.isEmpty) {
      return AuthStrings.passwordRequired.tr();
    }
    return null;
  }

  void _submit() {
    if (_missing != null) {
      return;
    }
    context.read<SignInCubit>().submit(signInName: _name.text, password: _password.text);
  }

  String? _fieldError(SignInState state, String field) {
    if (state is SignInIdle) {
      final Failure? f = state.failure;
      if (f is ValidationFailure && f.field == field) {
        return f.messageKey.tr();
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<SignInCubit, SignInState>(
      listener: (BuildContext context, SignInState state) {
        if (state is SignInOwner) {
          context.go(AppRoutes.registerPc, extra: state.member.id);
        }
      },
      builder: (BuildContext context, SignInState state) {
        final bool busy = state is SignInBusy || state is SignInOwner;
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
        final Failure? failure = state is SignInIdle ? state.failure : null;
        final String? missing = _missing;
        return WelcomeFrame(
          title: AuthStrings.welcomeTitle.tr(),
          intro: AuthStrings.welcomeIntro.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (failure != null && failure is! ValidationFailure) ...<Widget>[
                FailureBanner(failure: failure),
                const SizedBox(height: AppSizes.s16),
              ],
              AppTextField(
                key: const ValueKey<String>('sign_in_name'),
                controller: _name,
                label: AuthStrings.fieldsSignInName.tr(),
                hint: AuthStrings.fieldsSignInNameHint.tr(),
                errorText: _fieldError(state, AuthFields.signInName),
                autofocus: true,
                ltr: true,
                enabled: !busy,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: AppSizes.s16),
              AppPasswordField(
                key: const ValueKey<String>('password'),
                controller: _password,
                label: AuthStrings.fieldsPassword.tr(),
                showLabel: AuthStrings.fieldsShowPassword.tr(),
                hideLabel: AuthStrings.fieldsHidePassword.tr(),
                errorText: _fieldError(state, AuthFields.password),
                enabled: !busy,
                onChanged: (_) => setState(() {}),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: AppSizes.s20),
              AppButton(
                key: const ValueKey<String>('sign_in_button'),
                label: AuthStrings.signIn.tr(),
                size: AppButtonSize.lg,
                expand: true,
                isLoading: busy,
                onPressed: missing == null ? _submit : null,
              ),
              if (missing != null) ...<Widget>[
                const SizedBox(height: AppSizes.s8),
                Text(
                  missing,
                  textAlign: TextAlign.center,
                  style: context.type.caption.copyWith(color: context.colors.textMuted),
                ),
              ],
              const SizedBox(height: AppSizes.s16),
              Text(
                AuthStrings.welcomeInternetOnce.tr(),
                textAlign: TextAlign.center,
                style: context.type.caption.copyWith(color: context.colors.textMuted),
              ),
            ],
          ),
        );
      },
    );
  }
}
