import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/presentation/manager/staff_cubits.dart';
import 'package:synapse/features/settings/presentation/widgets/preset_role_picker.dart';
import 'package:synapse/features/settings/presentation/widgets/staff_forms.dart';
import 'package:synapse/features/settings/presentation/widgets/temporary_password_panel.dart';

/// "Add a member": name, sign-in name, temporary password and role. Once added, the temporary
/// password is shown once with "Copy" and "Print slip".
///
/// [roles] are the clinic's roles: every preset it has is offered (Reception, Room assistant,
/// Cashier, Branch manager, Accountant, Owner). [roleKey] chooses one at the start (the setup guide's
/// suggestion); Reception otherwise.
Future<void> showAddMemberSheet(
  BuildContext context, {
  required StaffActionCubit Function() createCubit,
  List<Role> roles = const <Role>[],
  Stream<List<Role>>? rolesStream,
  String? roleKey,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<StaffActionCubit>(
        create: (_) => createCubit(),
        child: BlocConsumer<StaffActionCubit, StaffActionState>(
          listener: (BuildContext context, StaffActionState state) {
            if (state is StaffActionDone) {
              AppToast.show(context, message: StaffStrings.added.tr(), tone: AppTone.success);
            }
          },
          builder: (BuildContext context, StaffActionState state) => StreamBuilder<List<Role>>(
            // The clinic's roles may still be loading when the sheet opens: follow them.
            stream: rolesStream,
            initialData: roles,
            builder: (BuildContext context, AsyncSnapshot<List<Role>> snap) => _AddBody(
              state: state,
              roles: snap.data ?? roles,
              roleKey: roleKey,
              onClose: () => Navigator.of(sheet).pop(),
            ),
          ),
        ),
      );
    },
  );
}

class _AddBody extends StatefulWidget {
  const _AddBody({
    required this.state,
    required this.roles,
    required this.roleKey,
    required this.onClose,
  });

  final StaffActionState state;
  final List<Role> roles;
  final String? roleKey;
  final VoidCallback onClose;

  @override
  State<_AddBody> createState() => _AddBodyState();
}

class _AddBodyState extends State<_AddBody> {
  final TextEditingController _name = TextEditingController();
  final TextEditingController _signIn = TextEditingController();
  final TextEditingController _password = TextEditingController();
  late String _role = _initialRole();
  MemberGender? _gender;

  String _initialRole() {
    final List<String> keys = availableRoleChoices(widget.roles);
    final String? wanted = widget.roleKey;
    return wanted != null && keys.contains(wanted) ? wanted : recommendedRoleKey;
  }

  @override
  void dispose() {
    _name.dispose();
    _signIn.dispose();
    _password.dispose();
    super.dispose();
  }

  void _save() {
    final Role? custom = customRoleOf(widget.roles, _role);
    final String role = custom == null ? _role : RoleKey.receptionist.value;
    final bool fixed = role == RoleKey.owner.value || role == RoleKey.receptionist.value;
    context.read<StaffActionCubit>().create(
      CreateStaffParams(
        displayName: _name.text,
        signInName: _signIn.text,
        password: _password.text,
        roleKey: RoleKey.fromValue(role),
        presetKey: fixed ? null : role,
        roleId: custom?.id,
        gender: _gender,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.state is StaffActionDone) {
      return AppSideSheet(
        title: StaffStrings.addTitle.tr(),
        closeTooltip: StaffStrings.back.tr(),
        onCloseRequested: widget.onClose,
        footer: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            AppButton(
              key: const ValueKey<String>('staff_add_done'),
              label: StaffStrings.slipDone.tr(),
              onPressed: widget.onClose,
            ),
          ],
        ),
        child: TemporaryPasswordPanel(
          memberName: _name.text.trim(),
          signInName: AuthValidators.tidySignInName(_signIn.text),
          temporaryPassword: _password.text,
        ),
      );
    }
    final bool busy = widget.state is StaffActionBusy;
    final Failure? failure = widget.state is StaffActionIdle
        ? (widget.state as StaffActionIdle).failure
        : null;
    return AppSideSheet(
      title: StaffStrings.addTitle.tr(),
      closeTooltip: StaffStrings.back.tr(),
      onCloseRequested: widget.onClose,
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          AppButton(
            key: const ValueKey<String>('staff_add_save'),
            label: StaffStrings.addSave.tr(),
            isLoading: busy,
            onPressed: busy || !LicenceWriteScope.canWrite(context) ? null : _save,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          FormNotice(failure: failure),
          StaffNameFields(name: _name, signIn: _signIn, failure: failure),
          TemporaryPasswordField(
            controller: _password,
            errorText: fieldError(failure, AuthFields.password),
          ),
          PresetRolePicker(
            roles: widget.roles,
            value: _role,
            onChanged: (String k) => setState(() => _role = k),
          ),
          GenderPicker(value: _gender, onChanged: (MemberGender? g) => setState(() => _gender = g)),
        ],
      ),
    );
  }
}
