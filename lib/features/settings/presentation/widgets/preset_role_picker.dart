import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/role_names.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/features/roles/domain/entities/role.dart';

/// The preset keys a new member can be added with in this clinic, in picker order. Without the
/// clinic's roles (plain tests, roles not synced yet) only Reception and Owner, which every clinic has.
List<String> availablePresetKeys(List<Role> roles) {
  if (roles.isEmpty) {
    return const <String>['receptionist', 'owner'];
  }
  final Set<String> have = <String>{for (final Role r in roles) ?r.key};
  return <String>[
    for (final String k in presetRoleKeys)
      if (have.contains(k)) k,
  ];
}

/// The picker value of a role the owner made (it has no preset key).
const String customRolePrefix = 'role:';

/// Every role a new member can be added with: the presets this clinic has, then the roles the owner
/// made (Settings › Roles), each as `role:<id>`. The doctor role is given from the doctor's page.
List<String> availableRoleChoices(List<Role> roles) => <String>[
  ...availablePresetKeys(roles),
  for (final Role r in roles)
    if (r.key == null || (!presetRoleKeys.contains(r.key) && r.key != 'doctor'))
      '$customRolePrefix${r.id}',
];

/// The role behind a `role:<id>` picker value, or null for a preset key.
Role? customRoleOf(List<Role> roles, String value) => value.startsWith(customRolePrefix)
    ? roles.where((Role r) => r.id == value.substring(customRolePrefix.length)).firstOrNull
    : null;

/// The name of a preset in this clinic: the owner's own name when renamed, else the translated one.
String presetLabelIn(List<Role> roles, String key) {
  final Role? r = roles.where((Role x) => x.key == key).firstOrNull;
  return r == null ? presetRoleName(key) : roleNameLabel(r.name, key: r.key);
}

/// "Role": one row per preset with what it may do in one line; Reception is marked recommended
/// (specs/012 ui-contract Page 8).
class PresetRolePicker extends StatelessWidget {
  const PresetRolePicker({
    required this.roles,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// The clinic's roles: the presets it has and the roles the owner made are offered.
  final List<Role> roles;
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppInfoLabel(
          label: StaffStrings.fieldRole.tr(),
          help: StaffStrings.infoRole.tr(),
          description: StaffStrings.descRole.tr(),
        ),
        AppCard(
          key: const ValueKey<String>('role_picker'),
          padding: const EdgeInsets.all(AppSizes.s4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final String k in availableRoleChoices(roles))
                Semantics(
                  selected: k == value,
                  inMutuallyExclusiveGroup: true,
                  child: AppListTile(
                    key: ValueKey<String>('role_option_$k'),
                    title: customRoleOf(roles, k)?.name ?? presetLabelIn(roles, k),
                    description: customRoleOf(roles, k) == null ? roleOneLiner(k) : null,
                    selected: k == value,
                    leading: Icon(
                      k == value ? AppIcons.checkCircle : AppIcons.user,
                      color: k == value ? c.primary : c.textMuted,
                    ),
                    trailing: k == recommendedRoleKey
                        ? AppStatusChip(
                            label: StaffStrings.roleRecommended.tr(),
                            tone: AppTone.primary,
                          )
                        : null,
                    onPressed: () => onChanged(k),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
