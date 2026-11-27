import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/strings/permission_strings.dart';
import 'package:synapse/core/strings/staff_strings.dart';

/// The role presets a member can be added with, in the order the role picker shows them. The
/// receptionist comes first: it is the recommended choice (specs/012 ui-contract Page 8).
const List<String> presetRoleKeys = <String>[
  'receptionist',
  'room_assistant',
  'cashier',
  'branch_manager',
  'accountant',
  'owner',
];

/// The recommended preset for a new member.
const String recommendedRoleKey = 'receptionist';

const Map<String, String> _names = <String, String>{
  'owner': PermissionStrings.roleNameOwner,
  'receptionist': PermissionStrings.roleNameReceptionist,
  'room_assistant': PermissionStrings.roleNameRoomAssistant,
  'cashier': PermissionStrings.roleNameCashier,
  'branch_manager': PermissionStrings.roleNameBranchManager,
  'accountant': PermissionStrings.roleNameAccountant,
  'doctor': PermissionStrings.roleNameDoctor,
  // The hidden role of the Synapse team (specs/016 US7); never offered, named where it shows.
  'synapse_team': AuthStrings.teamName,
};

const Map<String, String> _lines = <String, String>{
  'owner': StaffStrings.roleLineOwner,
  'receptionist': StaffStrings.roleLineReceptionist,
  'room_assistant': StaffStrings.roleLineRoomAssistant,
  'cashier': StaffStrings.roleLineCashier,
  'branch_manager': StaffStrings.roleLineBranchManager,
  'accountant': StaffStrings.roleLineAccountant,
};

/// A role's name as people read it. Presets are stored with their key as the name ("cashier"), so
/// they are shown translated while the name still equals the key; a renamed preset or a custom
/// role shows the clinic's own name. [key] is the role's key when known (null for a custom role,
/// or when only the name is at hand).
String roleNameLabel(String name, {String? key}) {
  final String? k = _names.containsKey(name) && (key == null || key == name) ? name : null;
  return k == null ? name : _names[k]!.tr();
}

/// The translated name of a preset by its key ("Reception", "Room assistant"…).
String presetRoleName(String key) => _names[key]?.tr() ?? key;

/// What a preset may do, in one line ("Books, checks in, collects."); null for other roles.
String? roleOneLiner(String? key) => key == null ? null : _lines[key]?.tr();

/// The translated name of a role by its key (lock screen, My panel, staff lists). Owner and Reception
/// keep their sign-in wording; every other preset shows its own name, never "Reception" (review D
/// item 21: the app used to read accountant, branch manager, doctor, room assistant and cashier as
/// receptionist).
String roleKeyLabel(RoleKey key) => switch (key) {
  RoleKey.owner => AuthStrings.rolesOwner.tr(),
  RoleKey.receptionist => AuthStrings.rolesReceptionist.tr(),
  RoleKey.synapseTeam => AuthStrings.teamName.tr(),
  _ => presetRoleName(key.value),
};
