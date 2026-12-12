import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/domain/entities/effective_permissions.dart';
import 'package:synapse/core/auth/domain/entities/member_entity.dart';
import 'package:synapse/core/auth/domain/entities/member_gender.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/auth/domain/validators/auth_validators.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/domain/params/roles_params.dart';
import 'package:synapse/features/settings/domain/params/staff_params.dart';
import 'package:synapse/features/settings/presentation/manager/staff_cubits.dart';
import 'package:synapse/features/settings/presentation/widgets/member_permissions_editor.dart';
import 'package:synapse/features/settings/presentation/widgets/staff_forms.dart';

enum _Mode { menu, reset, disable, unlock, permissions }

/// One member: change the role, reset the password, turn the account off or on.
Future<void> showMemberSheet(
  BuildContext context, {
  required MemberEntity member,
  required bool online,
  required StaffActionCubit Function() createCubit,
  List<Role>? roles,
  List<DoctorEntity> doctors = const <DoctorEntity>[],
  Set<String> takenDoctorIds = const <String>{},
  bool canEditPermissions = false,
  String? selfId,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) {
      return BlocProvider<StaffActionCubit>(
        create: (_) => createCubit(),
        child: BlocConsumer<StaffActionCubit, StaffActionState>(
          listener: (BuildContext context, StaffActionState state) {
            if (state is StaffActionDone) {
              Navigator.of(sheet).pop();
              AppToast.show(
                context,
                message: switch (state.what) {
                  StaffDone.added => StaffStrings.added,
                  StaffDone.reset => StaffStrings.resetDone,
                  StaffDone.disabled => StaffStrings.disabledDone,
                  StaffDone.enabled => StaffStrings.enabledDone,
                  StaffDone.roleChanged => StaffStrings.roleDone,
                  StaffDone.genderChanged => StaffStrings.genderDone,
                  StaffDone.doctorChanged => StaffStrings.doctorDone,
                  StaffDone.unlocked => StaffStrings.unlockDone,
                  StaffDone.permissionsChanged => StaffStrings.ownPermsDone,
                }.tr(),
                tone: AppTone.success,
              );
            }
          },
          builder: (BuildContext context, StaffActionState state) => _MemberBody(
            member: member,
            online: online,
            roles: roles ?? const <Role>[],
            doctors: doctors,
            takenDoctorIds: takenDoctorIds,
            canEditPermissions: canEditPermissions,
            selfId: selfId,
            state: state,
            onClose: () => Navigator.of(sheet).pop(),
          ),
        ),
      );
    },
  );
}

class _MemberBody extends StatefulWidget {
  const _MemberBody({
    required this.member,
    required this.online,
    required this.roles,
    required this.doctors,
    required this.takenDoctorIds,
    required this.state,
    required this.onClose,
    this.canEditPermissions = false,
    this.selfId,
  });

  final MemberEntity member;
  final bool online;

  /// The clinic's roles (slice 007). Empty shows the fixed Owner / Receptionist choice.
  final List<Role> roles;

  /// Doctors this member may be linked to, and those already linked to someone else.
  final List<DoctorEntity> doctors;
  final Set<String> takenDoctorIds;

  /// The signed-in member holds roles.edit (specs/031 A); [selfId] is them (never their own permissions).
  final bool canEditPermissions;
  final String? selfId;
  final StaffActionState state;
  final VoidCallback onClose;

  @override
  State<_MemberBody> createState() => _MemberBodyState();
}

class _MemberBodyState extends State<_MemberBody> {
  final TextEditingController _password = TextEditingController();
  final TextEditingController _reason = TextEditingController();
  _Mode _mode = _Mode.menu;
  late RoleKey _role = widget.member.roleKey;
  late MemberGender? _gender = widget.member.gender;
  late String? _roleId = widget.member.roleId;
  late String? _doctorId = widget.member.doctorId;
  late String? _assistsId = widget.member.assistsDoctorId;
  late Map<String, PermissionOverride> _overrides = widget.member.permissionOverrides;
  Future<bool>? _locked;

  @override
  void dispose() {
    _password.dispose();
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MemberEntity m = widget.member;
    final bool busy = widget.state is StaffActionBusy;
    final bool canAct = widget.online && !busy;
    final Failure? failure = widget.state is StaffActionIdle
        ? (widget.state as StaffActionIdle).failure
        : null;
    final StaffActionCubit cubit = context.read<StaffActionCubit>();
    _locked ??= widget.online && cubit.unlockSignInUsecase != null
        ? cubit.signInLocked(m.id)
        : Future<bool>.value(false);
    final bool useRoles =
        widget.roles.isNotEmpty && m.roleId != null && cubit.setMemberRoleUsecase != null;
    final Role? role = widget.roles.where((Role r) => r.id == m.roleId).firstOrNull;

    final Widget body;
    Widget? footer;
    switch (_mode) {
      case _Mode.menu:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            FormNotice(failure: failure),
            if (useRoles)
              AppSelect<Role>(
                key: const ValueKey<String>('member_role_select'),
                items: widget.roles,
                labelOf: (Role r) => roleNameLabel(r.name, key: r.key),
                value: widget.roles.where((Role r) => r.id == _roleId).firstOrNull,
                label: StaffStrings.fieldRole.tr(),
                help: StaffStrings.infoRole.tr(),
                // What the chosen preset may do, in one line; the general line for other roles.
                description:
                    roleOneLiner(
                      widget.roles.where((Role r) => r.id == _roleId).firstOrNull?.key,
                    ) ??
                    StaffStrings.descRole.tr(),
                placeholder: StaffStrings.fieldRole.tr(),
                onChanged: (Role r) => setState(() => _roleId = r.id),
              )
            else
              RolePicker(value: _role, onChanged: (RoleKey r) => setState(() => _role = r)),
            GenderPicker(
              value: _gender,
              onChanged: (MemberGender? g) => setState(() => _gender = g),
            ),
            AppButton(
              key: const ValueKey<String>('member_gender_save'),
              label: StaffStrings.genderSave.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: canAct && _gender != m.gender
                  ? () => cubit.setGender(SetGenderParams(memberId: m.id, gender: _gender))
                  : null,
            ),
            if (cubit.setDoctorUsecase != null) ...<Widget>[
              AppSelect<DoctorEntity?>(
                key: const ValueKey<String>('member_doctor_select'),
                items: <DoctorEntity?>[
                  null,
                  for (final DoctorEntity d in widget.doctors)
                    if (!widget.takenDoctorIds.contains(d.id)) d,
                ],
                labelOf: (DoctorEntity? d) => d?.displayName ?? StaffStrings.doctorNone.tr(),
                value: widget.doctors.where((DoctorEntity d) => d.id == _doctorId).firstOrNull,
                label: StaffStrings.doctorField.tr(),
                help: StaffStrings.infoDoctor.tr(),
                description: StaffStrings.descDoctor.tr(),
                placeholder: StaffStrings.doctorNone.tr(),
                onChanged: (DoctorEntity? d) => setState(() => _doctorId = d?.id),
              ),
              AppButton(
                key: const ValueKey<String>('member_doctor_save'),
                label: StaffStrings.doctorSave.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: canAct && _doctorId != m.doctorId
                    ? () => cubit.setDoctor(
                        SetMemberDoctorParams(memberId: m.id, doctorId: _doctorId),
                      )
                    : null,
              ),
            ],
            if (cubit.setAssistsDoctorUsecase != null && m.doctorId == null) ...<Widget>[
              AppSelect<DoctorEntity?>(
                key: const ValueKey<String>('member_assists_select'),
                items: <DoctorEntity?>[null, ...widget.doctors],
                labelOf: (DoctorEntity? d) => d?.displayName ?? StaffStrings.assistsNone.tr(),
                value: widget.doctors.where((DoctorEntity d) => d.id == _assistsId).firstOrNull,
                label: StaffStrings.assistsField.tr(),
                help: StaffStrings.infoAssists.tr(),
                description: StaffStrings.descAssists.tr(),
                placeholder: StaffStrings.assistsNone.tr(),
                onChanged: (DoctorEntity? d) => setState(() => _assistsId = d?.id),
              ),
              AppButton(
                key: const ValueKey<String>('member_assists_save'),
                label: StaffStrings.assistsSave.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: canAct && _assistsId != m.assistsDoctorId
                    ? () => cubit.setAssistsDoctor(
                        SetMemberDoctorParams(memberId: m.id, doctorId: _assistsId),
                      )
                    : null,
              ),
            ],
            AppButton(
              key: const ValueKey<String>('member_role_save'),
              label: StaffStrings.roleSave.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: !canAct
                  ? null
                  : useRoles
                  ? (_roleId != null && _roleId != m.roleId
                        ? () => cubit.setMemberRole(
                            SetMemberRoleParams(memberId: m.id, roleId: _roleId!),
                          )
                        : null)
                  : (_role != m.roleKey
                        ? () => cubit.setRole(SetRoleParams(memberId: m.id, roleKey: _role))
                        : null),
            ),
            if (cubit.setPermissionsUsecase != null && widget.canEditPermissions && role != null)
              _ownPermsEntry(context, m, role, canAct),
            // Review D item 9: password sign-in paused after wrong tries; the owner lifts it with a reason.
            FutureBuilder<bool>(
              future: _locked,
              builder: (BuildContext context, AsyncSnapshot<bool> locked) => locked.data ?? false
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSizes.s8,
                      children: <Widget>[
                        Text(StaffStrings.unlockLocked.tr()),
                        AppButton(
                          key: const ValueKey<String>('member_unlock'),
                          label: StaffStrings.unlockAction.tr(),
                          onPressed: canAct ? () => setState(() => _mode = _Mode.unlock) : null,
                        ),
                      ],
                    )
                  : const SizedBox.shrink(),
            ),
            AppButton(
              key: const ValueKey<String>('member_reset'),
              label: StaffStrings.actionReset.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: canAct ? () => setState(() => _mode = _Mode.reset) : null,
            ),
            if (m.isActive)
              AppButton(
                key: const ValueKey<String>('member_disable'),
                label: StaffStrings.actionDisable.tr(),
                variant: AppButtonVariant.danger,
                onPressed: canAct ? () => setState(() => _mode = _Mode.disable) : null,
              )
            else
              AppButton(
                key: const ValueKey<String>('member_enable'),
                label: StaffStrings.enable.tr(),
                isLoading: busy,
                onPressed: canAct
                    ? () => cubit.setActive(SetActiveParams(memberId: m.id, isActive: true))
                    : null,
              ),
          ],
        );
      case _Mode.reset:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            FormNotice(failure: failure),
            Text(StaffStrings.resetHelp.tr()),
            TemporaryPasswordField(
              controller: _password,
              errorText: fieldError(failure, AuthFields.password),
            ),
          ],
        );
        footer = SheetSaveFooter(
          saveKey: 'reset_save',
          label: StaffStrings.resetSave.tr(),
          busy: busy,
          canAct: canAct,
          onSave: () =>
              cubit.reset(ResetPasswordParams(memberId: m.id, temporaryPassword: _password.text)),
        );
      case _Mode.disable:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            FormNotice(failure: failure),
            Text(StaffStrings.disableHelp.tr()),
            AppTextField(
              key: const ValueKey<String>('disable_reason'),
              controller: _reason,
              label: StaffStrings.fieldReason.tr(),
              help: StaffStrings.infoReason.tr(),
              description: StaffStrings.descReason.tr(),
              autofocus: true,
              errorText: fieldError(failure, AuthFields.reason),
            ),
          ],
        );
        footer = SheetSaveFooter(
          saveKey: 'disable_save',
          label: StaffStrings.disableSave.tr(),
          busy: busy,
          canAct: canAct,
          danger: true,
          onSave: () => cubit.setActive(
            SetActiveParams(memberId: m.id, isActive: false, reason: _reason.text),
          ),
        );
      case _Mode.permissions:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            FormNotice(failure: failure),
            MemberPermissionsEditor(
              role: role?.permissions ?? const <String>{},
              roleKey: role?.key,
              value: _overrides,
              enabled: canAct,
              onChanged: (Map<String, PermissionOverride> v) => setState(() => _overrides = v),
            ),
          ],
        );
        footer = SheetSaveFooter(
          saveKey: 'own_perms_save',
          label: StaffStrings.ownPermsSave.tr(),
          busy: busy,
          canAct: canAct && !mapEquals(_overrides, m.permissionOverrides),
          onSave: () => cubit.setPermissions(
            SetMemberPermissionsParams(memberId: m.id, overrides: _overrides),
          ),
        );
      case _Mode.unlock:
        body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            FormNotice(failure: failure),
            Text(StaffStrings.unlockLocked.tr()),
            AppTextField(
              key: const ValueKey<String>('unlock_reason'),
              controller: _reason,
              label: StaffStrings.fieldReason.tr(),
              placeholder: StaffStrings.unlockReason.tr(),
              autofocus: true,
              errorText: fieldError(failure, AuthFields.reason),
            ),
          ],
        );
        footer = SheetSaveFooter(
          saveKey: 'unlock_save',
          label: StaffStrings.unlockAction.tr(),
          busy: busy,
          canAct: canAct,
          onSave: () =>
              cubit.unlockSignIn(UnlockSignInParams(memberId: m.id, reason: _reason.text)),
        );
    }

    return AppSideSheet(
      title: m.displayName,
      closeTooltip: StaffStrings.back.tr(),
      onCloseRequested: _mode == _Mode.menu
          ? widget.onClose
          : () => setState(() => _mode = _Mode.menu),
      footer: footer,
      child: body,
    );
  }

  /// "Own permissions" in the member's menu, with how far the member differs from the role. The owner and the
  /// signed-in member themselves are shown why it is closed (the server refuses both).
  Widget _ownPermsEntry(BuildContext context, MemberEntity m, Role role, bool canAct) {
    final bool owner = role.key == 'owner';
    final bool self = m.id == widget.selfId;
    final int diff = EffectivePermissions.differences(
      role: role.permissions,
      roleKey: role.key,
      overrides: m.permissionOverrides,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s4,
      children: <Widget>[
        AppButton(
          key: const ValueKey<String>('member_own_perms'),
          label: StaffStrings.ownPermsOpen.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: canAct && !owner && !self
              ? () => setState(() {
                  _overrides = m.permissionOverrides;
                  _mode = _Mode.permissions;
                })
              : null,
        ),
        Text(
          owner
              ? StaffStrings.ownPermsOwner.tr()
              : self
              ? StaffStrings.ownPermsSelf.tr()
              : diff == 0
              ? StaffStrings.ownPermsSame.tr()
              : StaffStrings.ownPermsDiffers.counted(diff),
          key: const ValueKey<String>('member_own_perms_line'),
          style: context.type.caption.copyWith(
            color: diff > 0 && !owner ? context.colors.warning : context.colors.textMuted,
          ),
        ),
      ],
    );
  }
}
