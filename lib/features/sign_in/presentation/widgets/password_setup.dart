import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_password_field.dart';
import 'package:synapse/features/sign_in/presentation/widgets/failure_banner.dart';

/// New password typed twice, after an Owner reset the old one.
class PasswordSetup extends StatefulWidget {
  const PasswordSetup({required this.onSave, required this.busy, this.failure, super.key});

  final void Function(String password, String confirm) onSave;
  final bool busy;
  final Failure? failure;

  @override
  State<PasswordSetup> createState() => _PasswordSetupState();
}

class _PasswordSetupState extends State<PasswordSetup> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _confirm = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  bool get _ready => _password.text.isNotEmpty && _confirm.text.isNotEmpty;

  void _save() {
    if (_ready && !widget.busy) {
      widget.onSave(_password.text, _confirm.text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Failure? f = widget.failure;
    final String? error = f is ValidationFailure && f.field == AuthFields.password
        ? f.messageKey.tr()
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (f != null && f is! ValidationFailure) ...<Widget>[
          FailureBanner(failure: f),
          const SizedBox(height: AppSizes.s16),
        ],
        AppPasswordField(
          key: const ValueKey<String>('new_password'),
          controller: _password,
          label: AuthStrings.passwordNew.tr(),
          showLabel: AuthStrings.fieldsShowPassword.tr(),
          hideLabel: AuthStrings.fieldsHidePassword.tr(),
          errorText: error,
          autofocus: true,
          enabled: !widget.busy,
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: AppSizes.s16),
        AppPasswordField(
          key: const ValueKey<String>('confirm_password'),
          controller: _confirm,
          label: AuthStrings.passwordConfirm.tr(),
          showLabel: AuthStrings.fieldsShowPassword.tr(),
          hideLabel: AuthStrings.fieldsHidePassword.tr(),
          enabled: !widget.busy,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: AppSizes.s20),
        AppButton(
          key: const ValueKey<String>('password_save'),
          label: AuthStrings.passwordSave.tr(),
          size: AppButtonSize.lg,
          expand: true,
          isLoading: widget.busy,
          onPressed: _ready ? _save : null,
        ),
      ],
    );
  }
}
