import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/auth/domain/entities/effective_permissions.dart';
import 'package:synapse/core/auth/domain/entities/permission_catalogue.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/staff_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/roles/presentation/widgets/permission_group_section.dart';

/// "Own permissions" of one member (specs/031 A): the role's permissions grouped like the role editor, each with
/// three choices: as the role / allow / deny. Deny wins; a denied requirement closes what needs it (shown).
class MemberPermissionsEditor extends StatelessWidget {
  const MemberPermissionsEditor({
    required this.role,
    required this.roleKey,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  /// The role's permission keys.
  final Set<String> role;
  final String? roleKey;
  final Map<String, PermissionOverride> value;
  final ValueChanged<Map<String, PermissionOverride>> onChanged;
  final bool enabled;

  /// [key] set to [o]; an allow also allows what it needs (like the role editor turns requirements on).
  static Map<String, PermissionOverride> choose(
    Set<String> role,
    Map<String, PermissionOverride> current,
    String key,
    PermissionOverride o,
  ) {
    final Map<String, PermissionOverride> next = <String, PermissionOverride>{...current};
    if (o == PermissionOverride.inherit) {
      next.remove(key);
    } else {
      next[key] = o;
    }
    if (o == PermissionOverride.allow) {
      final List<String> todo = <String>[key];
      final Set<String> seen = <String>{key};
      while (todo.isNotEmpty) {
        final String k = todo.removeLast();
        for (final String need in PermissionCatalogue.byKey[k]?.requires ?? const <String>[]) {
          if (next[need] == PermissionOverride.deny ||
              (!role.contains(need) && next[need] == null)) {
            next[need] = PermissionOverride.allow;
          }
          if (seen.add(need)) {
            todo.add(need);
          }
        }
      }
    }
    return EffectivePermissions.clean(role, next);
  }

  @override
  Widget build(BuildContext context) {
    final Set<String> eff = EffectivePermissions.of(role: role, roleKey: roleKey, overrides: value);
    final int diff = EffectivePermissions.differences(
      role: role,
      roleKey: roleKey,
      overrides: value,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s12,
      children: <Widget>[
        Text(StaffStrings.ownPermsIntro.tr(), style: context.type.body),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                diff == 0
                    ? StaffStrings.ownPermsSame.tr()
                    : StaffStrings.ownPermsDiffers.counted(diff),
                key: const ValueKey<String>('own_perms_summary'),
                style: context.type.title.copyWith(
                  color: diff == 0 ? context.colors.textMuted : context.colors.warning,
                ),
              ),
            ),
            AppButton(
              key: const ValueKey<String>('own_perms_reset'),
              label: StaffStrings.ownPermsReset.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: enabled && value.isNotEmpty
                  ? () => onChanged(const <String, PermissionOverride>{})
                  : null,
            ),
          ],
        ),
        for (final PermissionGroup g in PermissionGroup.values)
          _Group(
            group: g,
            role: role,
            effective: eff,
            value: value,
            enabled: enabled,
            onChoose: (String k, PermissionOverride o) => onChanged(choose(role, value, k, o)),
          ),
      ],
    );
  }
}

class _Group extends StatefulWidget {
  const _Group({
    required this.group,
    required this.role,
    required this.effective,
    required this.value,
    required this.enabled,
    required this.onChoose,
  });

  final PermissionGroup group;
  final Set<String> role;
  final Set<String> effective;
  final Map<String, PermissionOverride> value;
  final bool enabled;
  final void Function(String key, PermissionOverride o) onChoose;

  @override
  State<_Group> createState() => _GroupState();
}

class _GroupState extends State<_Group> {
  bool? _open;

  @override
  Widget build(BuildContext context) {
    final List<PermissionDef> defs = PermissionCatalogue.all
        .where((PermissionDef d) => d.group == widget.group && !d.isOwnerOnly)
        .toList();
    if (defs.isEmpty) {
      return const SizedBox.shrink();
    }
    final int changed = defs
        .where((PermissionDef d) => widget.role.contains(d.key) != widget.effective.contains(d.key))
        .length;
    final bool open = _open ?? changed > 0;
    final AppColors c = context.colors;
    return AppCard(
      key: ValueKey<String>('own_group_${permissionGroupKey(widget.group)}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          InkWell(
            onTap: () => setState(() => _open = !open),
            child: Padding(
              padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      'permission_groups.${permissionGroupKey(widget.group)}'.tr(),
                      style: context.type.title,
                    ),
                  ),
                  if (changed > 0)
                    Text(
                      StaffStrings.ownPermsGroupChanged.tr(args: <String>['$changed']),
                      style: context.type.caption.copyWith(color: c.warning),
                    ),
                  const SizedBox(width: AppSizes.s8),
                  Icon(open ? Icons.expand_less : AppIcons.chevronDown, size: 20),
                ],
              ),
            ),
          ),
          if (open)
            for (final PermissionDef d in defs) _row(context, d),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, PermissionDef d) {
    final AppColors c = context.colors;
    final bool inRole = widget.role.contains(d.key);
    final bool has = widget.effective.contains(d.key);
    final PermissionOverride v = widget.value[d.key] ?? PermissionOverride.inherit;
    // Held by the role and not denied, yet closed: one of its requirements is denied.
    final bool closedByNeed = inRole && !has && v != PermissionOverride.deny;
    return Padding(
      key: ValueKey<String>('own_perm_${d.key}'),
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          Text(_title(d.key), style: context.type.body),
          Text(_hint(d.key), style: context.type.caption.copyWith(color: c.textMuted)),
          IgnorePointer(
            ignoring: !widget.enabled,
            child: AppSegmented<PermissionOverride>(
              key: ValueKey<String>('own_seg_${d.key}'),
              segments: <AppSegment<PermissionOverride>>[
                AppSegment<PermissionOverride>(
                  value: PermissionOverride.inherit,
                  label: inRole
                      ? StaffStrings.ownPermsInheritOn.tr()
                      : StaffStrings.ownPermsInheritOff.tr(),
                ),
                AppSegment<PermissionOverride>(
                  value: PermissionOverride.allow,
                  label: StaffStrings.ownPermsAllow.tr(),
                ),
                AppSegment<PermissionOverride>(
                  value: PermissionOverride.deny,
                  label: StaffStrings.ownPermsDeny.tr(),
                ),
              ],
              value: v,
              onChanged: (PermissionOverride o) => widget.onChoose(d.key, o),
            ),
          ),
          if (closedByNeed)
            Text(
              StaffStrings.ownPermsClosedByNeed.tr(
                args: <String>[
                  d.requires
                      .where((String r) => !widget.effective.contains(r))
                      .map((String r) => 'permissions.$r.title'.tr())
                      .join(', '),
                ],
              ),
              style: context.type.caption.copyWith(color: c.warning),
            ),
        ],
      ),
    );
  }
}

String _title(String key) => 'permissions.$key.title'.tr();

String _hint(String key) => 'permissions.$key.hint'.tr();
