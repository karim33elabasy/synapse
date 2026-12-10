import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';
import 'package:synapse/features/roles/presentation/cubit/roles_cubit.dart';
import 'package:synapse/features/roles/presentation/widgets/delete_role_dialog.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// Settings → Roles and limits: system roles first, then custom roles A–Z (specs/007 ui-contract).
class RolesScreen extends StatelessWidget {
  const RolesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          leading: AppIconButton(
            key: const ValueKey<String>('back_to_settings'),
            icon: AppIcons.back(context),
            tooltip: CommonStrings.back.tr(),
            onPressed: () => context.go(AppRoutes.settings),
          ),
          title: RolesStrings.rolesTitle.tr(),
          primaryAction: AppButton(
            key: const ValueKey<String>('roles_new'),
            label: RolesStrings.rolesNew.tr(),
            icon: AppIcons.add,
            onPressed: () => context.go(AppRoutes.roleOf('new')),
          ),
        ),
        Expanded(
          child: OnlineScope(
            builder: (BuildContext context, bool online) => BlocBuilder<RolesCubit, RolesState>(
              builder: (_, RolesState s) => _body(context, s, online),
            ),
          ),
        ),
      ],
    );
  }

  Widget _body(BuildContext context, RolesState s, bool online) {
    if (!s.loaded) {
      return Semantics(label: RolesStrings.rolesLoading.tr(), child: const AppSkeleton(rows: 4));
    }
    if (s.roles.isEmpty) {
      return s.failure != null
          ? AppEmptyState(icon: AppIcons.error, title: RolesStrings.rolesError.tr())
          : AppEmptyState(
              icon: AppIcons.privacy,
              title: RolesStrings.rolesEmptyTitle.tr(),
              body: '',
              action: AppButton(
                label: RolesStrings.rolesEmptyAction.tr(),
                onPressed: () => context.go(AppRoutes.roleOf('new')),
              ),
            );
    }
    return ListView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
      children: <Widget>[
        if (!online)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: Text(
              RolesStrings.rolesOfflineStale.tr(),
              style: context.type.body.copyWith(color: context.colors.warning),
            ),
          ),
        if (s.failure != null)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: Text(
              s.failure!.messageKey.tr(),
              style: context.type.body.copyWith(color: context.colors.danger),
            ),
          ),
        for (final Role r in s.roles)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: _RoleCard(role: r, roles: s.roles, online: online, busy: s.busy),
          ),
      ],
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.role,
    required this.roles,
    required this.online,
    required this.busy,
  });

  final Role role;
  final List<Role> roles;
  final bool online;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final RolesCubit cubit = context.read<RolesCubit>();
    return AppCard(
      key: ValueKey<String>('role_${role.id}'),
      child: Wrap(
        spacing: AppSizes.s12,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        children: <Widget>[
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Wrap(
                spacing: AppSizes.s8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  Text(roleNameLabel(role.name, key: role.key), style: context.type.title),
                  if (role.key == null)
                    AppStatusChip(label: RolesStrings.rolesCustom.tr(), tone: AppTone.neutral),
                ],
              ),
              Text(
                RolesStrings.rolesMembers.counted(role.memberCount),
                style: context.type.caption.copyWith(color: context.colors.textMuted),
              ),
              if (role.exceptionCount > 0)
                Text(
                  RolesStrings.rolesExceptions.tr(args: <String>['${role.exceptionCount}']),
                  key: ValueKey<String>('role_exceptions_${role.id}'),
                  style: context.type.caption.copyWith(color: context.colors.warning),
                ),
              if (role.copiedFromName != null)
                Text(
                  RolesStrings.rolesCopiedFrom.tr(args: <String>[role.copiedFromName!]),
                  style: context.type.caption.copyWith(color: context.colors.textMuted),
                ),
              if (role.isOwner)
                Text(
                  RolesStrings.rolesOwnerLocked.tr(),
                  style: context.type.caption.copyWith(color: context.colors.textMuted),
                ),
            ],
          ),
          Wrap(
            spacing: AppSizes.s8,
            children: <Widget>[
              if (!role.isOwner)
                AppButton(
                  key: ValueKey<String>('copy_${role.id}'),
                  label: RolesStrings.rolesCopy.tr(),
                  icon: AppIcons.copy,
                  variant: AppButtonVariant.secondary,
                  onPressed: online && !busy ? () => _copy(context, cubit) : null,
                ),
              AppButton(
                key: ValueKey<String>('edit_${role.id}'),
                label: RolesStrings.rolesEdit.tr(),
                icon: AppIcons.edit,
                variant: AppButtonVariant.secondary,
                onPressed: () => context.go(AppRoutes.roleOf(role.id)),
              ),
              if (!role.isOwner)
                AppButton(
                  key: ValueKey<String>('delete_${role.id}'),
                  label: RolesStrings.rolesDelete.tr(),
                  variant: AppButtonVariant.danger,
                  onPressed: online && !busy ? () => _delete(context, cubit) : null,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _copy(BuildContext context, RolesCubit cubit) async {
    final TextEditingController name = TextEditingController(text: '${role.name} 2');
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: Text(RolesStrings.rolesCopy.tr()),
        content: AppTextField(controller: name, label: RolesStrings.rolesName.tr(), maxLength: 40),
        actions: <Widget>[
          AppButton(
            label: RolesStrings.rolesCancel.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          AppButton(
            key: const ValueKey<String>('copy_confirm'),
            label: RolesStrings.rolesCopy.tr(),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    final String text = name.text.trim();
    name.dispose();
    if (ok != true || text.isEmpty || !context.mounted) {
      return;
    }
    final String? id = await cubit.copyRole(role.id, text);
    if (id != null && context.mounted) {
      AppToast.show(context, message: RolesStrings.rolesSaved.tr());
    }
  }

  Future<void> _delete(BuildContext context, RolesCubit cubit) async {
    await showDeleteRoleDialog(context, role: role, roles: roles, cubit: cubit);
  }
}
