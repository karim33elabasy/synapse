import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_password_field.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/sign_in/presentation/widgets/failure_banner.dart';

/// Sign-in name and password with a button that says what is missing. Used by the first
/// sign-in on a new PC and by "Sign in" on the lock screen.
class CredentialsForm extends StatefulWidget {
  const CredentialsForm({
    required this.busy,
    required this.onSubmit,
    this.failure,
    this.footer,
    super.key,
  });

  final bool busy;
  final Failure? failure;
  final void Function(String signInName, String password) onSubmit;

  /// A small line under the button (for example "the internet is needed once").
  final String? footer;

  @override
  State<CredentialsForm> createState() => _CredentialsFormState();
}

class _CredentialsFormState extends State<CredentialsForm> {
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
    if (_missing == null && !widget.busy) {
      widget.onSubmit(_name.text, _password.text);
    }
  }

  String? _fieldError(String field) {
    final Failure? f = widget.failure;
    return f is ValidationFailure && f.field == field ? f.messageKey.tr() : null;
  }

  @override
  Widget build(BuildContext context) {
    final Failure? failure = widget.failure;
    final String? missing = _missing;
    return Column(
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
          errorText: _fieldError(AuthFields.signInName),
          autofocus: true,
          ltr: true,
          enabled: !widget.busy,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSizes.s16),
        AppPasswordField(
          key: const ValueKey<String>('password'),
          controller: _password,
          label: AuthStrings.fieldsPassword.tr(),
          showLabel: AuthStrings.fieldsShowPassword.tr(),
          hideLabel: AuthStrings.fieldsHidePassword.tr(),
          errorText: _fieldError(AuthFields.password),
          enabled: !widget.busy,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _submit(),
        ),
        const SizedBox(height: AppSizes.s20),
        AppButton(
          key: const ValueKey<String>('sign_in_button'),
          label: AuthStrings.signIn.tr(),
          size: AppButtonSize.lg,
          expand: true,
          isLoading: widget.busy,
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
        if (widget.footer != null) ...<Widget>[
          const SizedBox(height: AppSizes.s16),
          Text(
            widget.footer!,
            textAlign: TextAlign.center,
            style: context.type.caption.copyWith(color: context.colors.textMuted),
          ),
        ],
      ],
    );
  }
}
