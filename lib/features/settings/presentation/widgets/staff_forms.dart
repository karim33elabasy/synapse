import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_password_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

String roleLabel(RoleKey r) => switch (r) {
  RoleKey.owner => StaffStrings.roleOwner.tr(),
  RoleKey.receptionist => StaffStrings.roleReceptionist.tr(),
  RoleKey.synapseTeam => AuthStrings.teamName.tr(),
  _ => presetRoleName(r.value),
};

/// The member's role as shown in lists: a custom role by its name, a preset translated.
String memberRoleLabel(MemberEntity m) =>
    m.roleName == null ? roleLabel(m.roleKey) : roleNameLabel(m.roleName!);

/// The role choice (Owner or Receptionist).
class RolePicker extends StatelessWidget {
  const RolePicker({required this.value, required this.onChanged, super.key});

  final RoleKey value;
  final ValueChanged<RoleKey> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppSegmented<RoleKey>(
      key: const ValueKey<String>('role_picker'),
      label: StaffStrings.fieldRole.tr(),
      help: StaffStrings.infoRole.tr(),
      description: StaffStrings.descRole.tr(),
      value: value,
      onChanged: onChanged,
      segments: <AppSegment<RoleKey>>[
        // Without the clinic's roles only the two every clinic has, plus the member's own preset.
        for (final RoleKey r in <RoleKey>{RoleKey.owner, RoleKey.receptionist, value})
          if (r.assignable) AppSegment<RoleKey>(value: r, label: roleLabel(r)),
      ],
    );
  }
}

/// The gender choice (not set, female or male). It only chooses the Egyptian Arabic forms.
class GenderPicker extends StatelessWidget {
  const GenderPicker({required this.value, required this.onChanged, super.key});

  final MemberGender? value;
  final ValueChanged<MemberGender?> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppSegmented<MemberGender?>(
      key: const ValueKey<String>('gender_picker'),
      label: PatientsStrings.fieldGender.tr(),
      help: StaffStrings.infoGender.tr(),
      description: StaffStrings.descGender.tr(),
      value: value,
      onChanged: onChanged,
      segments: <AppSegment<MemberGender?>>[
        AppSegment<MemberGender?>(value: null, label: PatientsStrings.genderNotSet.tr()),
        AppSegment<MemberGender?>(
          value: MemberGender.female,
          label: PatientsStrings.genderFemale.tr(),
        ),
        AppSegment<MemberGender?>(value: MemberGender.male, label: PatientsStrings.genderMale.tr()),
      ],
    );
  }
}

/// The field-level error for [field], or null.
String? fieldError(Failure? f, String field) =>
    f is ValidationFailure && f.field == field ? f.messageKey.tr() : null;

/// A failure that is not about one field: shown as a notice above the form.
class FormNotice extends StatelessWidget {
  const FormNotice({required this.failure, super.key});

  final Failure? failure;

  @override
  Widget build(BuildContext context) {
    final Failure? f = failure;
    // Failures about one field are shown beside that field.
    if (f == null || f is ValidationFailure || f is SignInNameTakenFailure) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
      child: AppStatusChip(
        key: const ValueKey<String>('form_notice'),
        label: f.messageKey.tr(),
        tone: f is NeedsInternetFailure ? AppTone.info : AppTone.danger,
        icon: AppIcons.info,
      ),
    );
  }
}

class TemporaryPasswordField extends StatelessWidget {
  const TemporaryPasswordField({required this.controller, this.errorText, super.key});

  final TextEditingController controller;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    return AppPasswordField(
      key: const ValueKey<String>('temporary_password'),
      controller: controller,
      label: StaffStrings.fieldPassword.tr(),
      hint: StaffStrings.fieldPasswordHelp.tr(),
      help: StaffStrings.infoPassword.tr(),
      showLabel: AuthStrings.fieldsShowPassword.tr(),
      hideLabel: AuthStrings.fieldsHidePassword.tr(),
      errorText: errorText,
    );
  }
}

class StaffNameFields extends StatelessWidget {
  const StaffNameFields({required this.name, required this.signIn, this.failure, super.key});

  final TextEditingController name;
  final TextEditingController signIn;
  final Failure? failure;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppTextField(
          key: const ValueKey<String>('staff_name'),
          controller: name,
          label: StaffStrings.fieldName.tr(),
          help: StaffStrings.infoName.tr(),
          description: StaffStrings.descName.tr(),
          autofocus: true,
          errorText: fieldError(failure, AuthFields.displayName),
        ),
        AppTextField(
          key: const ValueKey<String>('staff_sign_in'),
          controller: signIn,
          label: StaffStrings.fieldSignIn.tr(),
          hint: StaffStrings.fieldSignInHelp.tr(),
          help: StaffStrings.infoSignIn.tr(),
          ltr: true,
          errorText: failure is SignInNameTakenFailure
              ? failure!.messageKey.tr()
              : fieldError(failure, AuthFields.signInName),
        ),
      ],
    );
  }
}

/// The save button at the end of a staff sheet's footer.
class SheetSaveFooter extends StatelessWidget {
  const SheetSaveFooter({
    required this.saveKey,
    required this.label,
    required this.busy,
    required this.canAct,
    required this.onSave,
    this.danger = false,
    super.key,
  });

  final String saveKey;
  final String label;
  final bool busy;
  final bool canAct;
  final VoidCallback onSave;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: <Widget>[
        AppButton(
          key: ValueKey<String>(saveKey),
          label: label,
          variant: danger ? AppButtonVariant.danger : AppButtonVariant.primary,
          isLoading: busy,
          onPressed: canAct ? onSave : null,
        ),
      ],
    );
  }
}
