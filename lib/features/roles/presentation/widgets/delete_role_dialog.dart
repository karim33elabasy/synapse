import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/presentation/cubit/roles_cubit.dart';

/// Delete a custom (or unused system) role. When people hold it, a replacement is required;
/// server refusals (`role_in_use`, `last_owner`) are shown inline and the dialog stays open.
Future<void> showDeleteRoleDialog(
  BuildContext context, {
  required Role role,
  required List<Role> roles,
  required RolesCubit cubit,
}) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext ctx) => _DeleteRoleDialog(role: role, roles: roles, cubit: cubit),
  );
}

class _DeleteRoleDialog extends StatefulWidget {
  const _DeleteRoleDialog({required this.role, required this.roles, required this.cubit});

  final Role role;
  final List<Role> roles;
  final RolesCubit cubit;

  @override
  State<_DeleteRoleDialog> createState() => _DeleteRoleDialogState();
}

class _DeleteRoleDialogState extends State<_DeleteRoleDialog> {
  Role? _replacement;
  String? _error;
  bool _busy = false;

  Future<void> _confirm() async {
    final bool needs = widget.role.memberCount > 0;
    if (needs && _replacement == null) {
      setState(() => _error = RolesStrings.rolesErrRoleInUse);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final bool ok = await widget.cubit.deleteRole(widget.role.id, replacementId: _replacement?.id);
    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.of(context).pop();
      return;
    }
    final String? key = widget.cubit.state.failure?.messageKey;
    widget.cubit.clearFailure();
    setState(() {
      _busy = false;
      _error = key ?? RolesStrings.rolesErrGeneric;
    });
  }

  @override
  Widget build(BuildContext context) {
    final List<Role> others = widget.roles.where((Role r) => r.id != widget.role.id).toList();
    final bool needs = widget.role.memberCount > 0;
    return AppDialog(
      title: RolesStrings.rolesDeleteTitle.tr(args: <String>[widget.role.name]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (needs) ...<Widget>[
            Text(
              RolesStrings.rolesMembers.counted(widget.role.memberCount),
              style: context.type.body,
            ),
            const SizedBox(height: AppSizes.s12),
            AppSelect<Role>(
              items: others,
              labelOf: (Role r) => r.name,
              value: _replacement,
              label: RolesStrings.rolesDeleteMove.counted(widget.role.memberCount),
              placeholder: RolesStrings.rolesDeleteMove.counted(widget.role.memberCount),
              onChanged: (Role? r) => setState(() {
                _replacement = r;
                _error = null;
              }),
            ),
          ],
          if (_error != null) ...<Widget>[
            const SizedBox(height: AppSizes.s12),
            Text(
              _error!.tr(),
              key: const ValueKey<String>('delete_role_error'),
              style: context.type.body.copyWith(color: context.colors.danger),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: RolesStrings.rolesCancel.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('delete_confirm'),
          label: RolesStrings.rolesDelete.tr(),
          variant: AppButtonVariant.danger,
          isLoading: _busy,
          onPressed: _busy ? null : _confirm,
        ),
      ],
    );
  }
}
