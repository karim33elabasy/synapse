import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/permission_catalogue.dart';
import 'package:synapse/core/strings/permission_strings.dart';
import 'package:synapse/core/strings/roles_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// The translation suffix of a permission group (`permission_groups.<suffix>`).
String permissionGroupKey(PermissionGroup g) => switch (g) {
  PermissionGroup.patients => 'patients',
  PermissionGroup.appointmentsQueue => 'appointments',
  PermissionGroup.visits => 'visits',
  PermissionGroup.billing => 'billing',
  PermissionGroup.cash => 'cash',
  PermissionGroup.clinicSetup => 'clinic_setup',
  PermissionGroup.staffDevices => 'staff_devices',
  PermissionGroup.approvalsAudit => 'approvals_audit',
  PermissionGroup.reports => 'reports',
  PermissionGroup.messages => 'messages',
  PermissionGroup.automation => 'automation',
  PermissionGroup.sites => 'sites',
};

/// One collapsible group of permissions with a "n of m" count and caution marks on sensitive keys.
class PermissionGroupSection extends StatefulWidget {
  const PermissionGroupSection({
    required this.group,
    required this.selected,
    required this.onToggle,
    this.enabled = true,
    this.alsoOn = const <String>[],
    this.alsoOff = const <String>[],
    super.key,
  });

  final PermissionGroup group;
  final Set<String> selected;
  final void Function(String key, bool on) onToggle;
  final bool enabled;
  final List<String> alsoOn;
  final List<String> alsoOff;

  @override
  State<PermissionGroupSection> createState() => _PermissionGroupSectionState();
}

class _PermissionGroupSectionState extends State<PermissionGroupSection> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final List<PermissionDef> defs = PermissionCatalogue.all
        .where((PermissionDef d) => d.group == widget.group)
        .toList();
    final int on = defs.where((PermissionDef d) => widget.selected.contains(d.key)).length;
    final String name = 'permission_groups.${permissionGroupKey(widget.group)}'.tr();
    return AppCard(
      key: ValueKey<String>('group_${permissionGroupKey(widget.group)}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(name, style: context.type.title)),
                  Text(
                    on == 0
                        ? RolesStrings.rolesGroupNone.tr()
                        : on == defs.length
                        ? RolesStrings.rolesGroupAll.tr()
                        : RolesStrings.rolesGroupCount.tr(args: <String>['$on', '${defs.length}']),
                    style: context.type.caption.copyWith(color: context.colors.textMuted),
                  ),
                  const SizedBox(width: AppSizes.s8),
                  Icon(_open ? Icons.expand_less : AppIcons.chevronDown, size: 20),
                ],
              ),
            ),
          ),
          if (_open)
            for (final PermissionDef d in defs) ...<Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: AppCheckbox(
                      key: ValueKey<String>('perm_${d.key}'),
                      value: widget.selected.contains(d.key),
                      label: 'permissions.${d.key}.title'.tr(),
                      onChanged: widget.enabled && !d.isOwnerOnly
                          ? (bool v) => widget.onToggle(d.key, v)
                          : null,
                    ),
                  ),
                  if (d.isOwnerOnly)
                    Tooltip(
                      message: PermissionStrings.permissionsOwnerOnlyLock.tr(),
                      child: Icon(AppIcons.lock, size: 18, color: context.colors.textMuted),
                    ),
                  if (d.isSensitive)
                    Tooltip(
                      message: RolesStrings.rolesSensitiveHint.tr(),
                      child: Icon(AppIcons.warning, size: 18, color: context.colors.warning),
                    ),
                ],
              ),
              Padding(
                padding: const EdgeInsetsDirectional.only(start: AppSizes.s32, bottom: AppSizes.s8),
                child: Text(
                  d.isOwnerOnly
                      ? '${'permissions.${d.key}.hint'.tr()} ${PermissionStrings.permissionsOwnerOnlyLock.tr()}.'
                      : 'permissions.${d.key}.hint'.tr(),
                  style: context.type.caption.copyWith(color: context.colors.textMuted),
                ),
              ),
            ],
          if (widget.alsoOn.isNotEmpty)
            _hint(
              context,
              RolesStrings.rolesAlsoTurnedOn.tr(
                args: <String>[
                  widget.alsoOn.map((String k) => 'permissions.$k.title'.tr()).join(', '),
                ],
              ),
            ),
          if (widget.alsoOff.isNotEmpty)
            _hint(
              context,
              RolesStrings.rolesAlsoTurnedOff.tr(
                args: <String>[
                  widget.alsoOff.map((String k) => 'permissions.$k.title'.tr()).join(', '),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _hint(BuildContext context, String text) => Padding(
    padding: const EdgeInsetsDirectional.only(top: AppSizes.s4),
    child: Text(text, style: context.type.caption.copyWith(color: context.colors.warning)),
  );
}
