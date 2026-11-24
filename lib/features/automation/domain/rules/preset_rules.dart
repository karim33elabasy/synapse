import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';

/// Presets are the Synapse team's (specs/017 US7, decision 8): only the clinic's hidden Synapse team member sees the
/// tab, applies a preset or saves a flow as one. The server checks it again.
abstract final class PresetRules {
  static final RegExp _key = RegExp(r'^[a-z][a-z0-9_]{1,60}$');

  static bool canUse(CurrentMember? m) =>
      m != null && m.isSystem && m.roleKey == RoleKey.synapseTeam;

  static bool validKey(String key) => _key.hasMatch(key.trim());

  /// A library key from a flow key (flow keys already follow the shape).
  static String keyFrom(String flowKey) {
    final String k = flowKey.trim().toLowerCase().replaceAll(RegExp('[^a-z0-9_]'), '_');
    return validKey(k) ? k : 'preset_${k.replaceAll(RegExp('^[^a-z]+'), '')}';
  }
}
