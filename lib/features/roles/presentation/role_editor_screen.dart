import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/auth/domain/entities/branch_entity.dart';
import 'package:synapse/core/auth/domain/entities/permission_catalogue.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/roles/presentation/cubit/role_editor_cubit.dart';
import 'package:synapse/features/roles/presentation/widgets/permission_group_section.dart';
import 'package:synapse/features/roles/presentation/widgets/role_limits_form.dart';

enum _Tab { permissions, limits }

/// Create or edit one role: name, permission groups, limits. Saving shows a summary first.
class RoleEditorScreen extends StatefulWidget {
  const RoleEditorScreen({
    required this.branches,
    required this.mode,
    this.currency = const CurrencyCode('EGP', 2),
    super.key,
  });

  final List<BranchEntity> branches;
  final DiscountLimitMode mode;

  /// The clinic's currency (the expense limit is typed in it).
  final CurrencyCode currency;

  @override
  State<RoleEditorScreen> createState() => _RoleEditorScreenState();
}

class _RoleEditorScreenState extends State<RoleEditorScreen> {
  _Tab _tab = _Tab.permissions;
  late final TextEditingController _name = TextEditingController(
    text: context.read<RoleEditorCubit>().state.name,
  );

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save(RoleEditorCubit cubit) async {
    final RoleSaveSummary s = cubit.summary();
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) =>
          _SummaryDialog(name: cubit.state.name.trim(), summary: s, isNew: cubit.original == null),
    );
    if (ok == true) {
      await cubit.submit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final RoleEditorCubit cubit = context.read<RoleEditorCubit>();
    return BlocConsumer<RoleEditorCubit, RoleEditorState>(
      listenWhen: (RoleEditorState a, RoleEditorState b) => !a.saved && b.saved,
      listener: (BuildContext context, RoleEditorState s) {
        AppToast.show(context, message: RolesStrings.rolesSaved.tr());
        context.go(AppRoutes.settingsRoles);
      },
      builder: (BuildContext context, RoleEditorState s) {
        final String? problem = cubit.problem;
        final bool locked = cubit.locked;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              title: cubit.original == null
                  ? RolesStrings.rolesNew.tr()
                  : RolesStrings.rolesEdit.tr(),
              leading: AppIconButton(
                key: const ValueKey<String>('editor_back'),
                icon: AppIcons.back(context),
                tooltip: RolesStrings.rolesCancel.tr(),
                onPressed: () => context.go(AppRoutes.settingsRoles),
              ),
              primaryAction: AppButton(
                key: const ValueKey<String>('role_save'),
                label: RolesStrings.rolesSave.tr(),
                isLoading: s.busy,
                onPressed: locked || problem != null || s.busy ? null : () => _save(cubit),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(AppSizes.s16),
                children: <Widget>[
                  if (locked)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                      child: AppStatusChip(
                        label: RolesStrings.rolesOwnerLocked.tr(),
                        icon: AppIcons.lock,
                      ),
                    ),
                  if ((cubit.original?.exceptionCount ?? 0) > 0)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                      child: AppStatusChip(
                        key: const ValueKey<String>('role_exceptions'),
                        label: RolesStrings.rolesExceptionsEditor.tr(
                          args: <String>['${cubit.original!.exceptionCount}'],
                        ),
                        tone: AppTone.warning,
                      ),
                    ),
                  AppTextField(
                    key: const ValueKey<String>('role_name'),
                    controller: _name,
                    label: RolesStrings.rolesName.tr(),
                    help: RolesStrings.rolesInfoName.tr(),
                    description: RolesStrings.rolesDescName.tr(),
                    enabled: !locked,
                    maxLength: 40,
                    errorText:
                        s.failure?.messageKey == 'roles.err_name_taken' ||
                            s.failure?.messageKey == 'roles.err_name_invalid'
                        ? s.failure!.messageKey.tr()
                        : null,
                    onChanged: cubit.rename,
                  ),
                  const SizedBox(height: AppSizes.s12),
                  AppTabs<_Tab>(
                    tabs: <AppTab<_Tab>>[
                      AppTab<_Tab>(
                        value: _Tab.permissions,
                        label: RolesStrings.rolesTabPermissions.tr(),
                      ),
                      AppTab<_Tab>(value: _Tab.limits, label: RolesStrings.rolesTabLimits.tr()),
                    ],
                    value: _tab,
                    onChanged: (_Tab t) => setState(() => _tab = t),
                  ),
                  const SizedBox(height: AppSizes.s12),
                  if (_tab == _Tab.permissions)
                    for (final PermissionGroup g in PermissionGroup.values) ...<Widget>[
                      PermissionGroupSection(
                        group: g,
                        selected: s.permissions,
                        enabled: !locked,
                        onToggle: (String k, bool on) => cubit.toggle(k, on: on),
                        alsoOn: _inGroup(g, s.alsoOn),
                        alsoOff: _inGroup(g, s.alsoOff),
                      ),
                      const SizedBox(height: AppSizes.s12),
                    ]
                  else
                    RoleLimitsForm(
                      limits: s.limits,
                      onChanged: cubit.setLimits,
                      branches: widget.branches,
                      mode: widget.mode,
                      currency: widget.currency,
                      canApprove: s.permissions.contains('admin.approve_requests'),
                      enabled: !locked,
                      errorKey: s.limits.validate(),
                    ),
                  if (s.failure != null &&
                      s.failure!.messageKey != 'roles.err_name_taken' &&
                      s.failure!.messageKey != 'roles.err_name_invalid')
                    Padding(
                      padding: const EdgeInsets.only(top: AppSizes.s12),
                      child: Text(
                        s.failure!.messageKey.tr(),
                        key: const ValueKey<String>('editor_error'),
                        style: context.type.body.copyWith(color: context.colors.danger),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  List<String> _inGroup(PermissionGroup g, List<String> keys) =>
      keys.where((String k) => PermissionCatalogue.byKey[k]?.group == g).toList();
}

class _SummaryDialog extends StatelessWidget {
  const _SummaryDialog({required this.name, required this.summary, required this.isNew});

  final String name;
  final RoleSaveSummary summary;
  final bool isNew;

  @override
  Widget build(BuildContext context) {
    String names(List<String> keys) =>
        keys.map((String k) => 'permissions.$k.title'.tr()).join(', ');
    String joined(String label, List<String> keys) => '$label: ${names(keys)}';
    Widget line(String label, List<String> keys, {Color? color}) => keys.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: AppSizes.s8),
            child: Text(joined(label, keys), style: context.type.body.copyWith(color: color)),
          );
    return AppDialog(
      title: RolesStrings.rolesSummaryTitle.tr(args: <String>[name]),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          if (summary.memberCount > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSizes.s8),
              child: Text(
                RolesStrings.rolesSummaryMembers.tr(args: <String>['${summary.memberCount}']),
              ),
            ),
          line(RolesStrings.rolesSummaryAdded.tr(), summary.plainAdded),
          line(RolesStrings.rolesSummaryRemoved.tr(), summary.plainRemoved),
          if (summary.sensitiveAdded.isNotEmpty || summary.sensitiveRemoved.isNotEmpty) ...<Widget>[
            Text(
              RolesStrings.rolesSummarySensitive.tr(),
              key: const ValueKey<String>('summary_sensitive'),
              style: context.type.title.copyWith(color: context.colors.warning),
            ),
            line(
              RolesStrings.rolesSummaryAdded.tr(),
              summary.sensitiveAdded,
              color: context.colors.warning,
            ),
            line(
              RolesStrings.rolesSummaryRemoved.tr(),
              summary.sensitiveRemoved,
              color: context.colors.warning,
            ),
          ],
          if (summary.limitsChanged) Text(RolesStrings.rolesSummaryLimits.tr()),
        ],
      ),
      actions: <Widget>[
        AppButton(
          key: const ValueKey<String>('summary_cancel'),
          label: RolesStrings.rolesCancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          key: const ValueKey<String>('summary_confirm'),
          label: RolesStrings.rolesSave.tr(),
          onPressed: () => Navigator.of(context).pop(true),
        ),
      ],
    );
  }
}
