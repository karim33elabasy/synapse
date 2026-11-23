import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/auth_strings.dart';

/// The hidden "Synapse team" member of a clinic (specs/016 US7): `members.is_system = 1`, role key
/// `synapse_team`. It is never listed with the staff or offered in a picker, and where history shows
/// who did something it reads "Synapse team" instead of the admin's own name.
abstract class SystemMember {
  /// The role key of the hidden member's role.
  static const String roleKey = 'synapse_team';

  /// What [nameSql] gives for the hidden member; [memberNameLabel] turns it into words.
  static const String nameMarker = '@synapse_team';

  /// SQL keeping only real staff, for a `members` row aliased [alias].
  static String staffOnlySql(String alias) => 'COALESCE($alias.is_system, 0) = 0';

  /// SQL keeping every role but the hidden one, for a `roles` row aliased [alias].
  static String rolesSql(String alias) => "COALESCE($alias.key, '') <> '$roleKey'";

  /// SQL for the name of a `members` row aliased [alias]: [nameMarker] for the hidden member.
  static String nameSql(String alias) =>
      "(CASE WHEN COALESCE($alias.is_system, 0) = 1 THEN '$nameMarker' ELSE $alias.display_name END)";
}

/// A member's name as people read it: "Synapse team" for the hidden member, else the name itself.
String memberNameLabel(String name) =>
    name == SystemMember.nameMarker ? AuthStrings.teamName.tr() : name;

/// [memberNameLabel] for a name that may be missing.
String? memberNameLabelOrNull(String? name) => name == null ? null : memberNameLabel(name);
