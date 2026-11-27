/// The role keys the app tells apart: the preset roles (their `roles.key`) and the hidden Synapse team.
/// A custom role has no key and an unknown value reads as the least powerful role, so a key added on
/// the server never breaks the app. Access is never decided by the key: the app and the server test
/// permission keys (constitution IV); the key only names the preset.
enum RoleKey {
  owner('owner'),
  receptionist('receptionist'),
  accountant('accountant'),
  branchManager('branch_manager'),
  doctor('doctor'),
  roomAssistant('room_assistant'),
  cashier('cashier'),

  /// The hidden "Synapse team" role (specs/016 US7): every permission, never offered in a picker.
  synapseTeam('synapse_team');

  const RoleKey(this.value);

  final String value;

  /// Whether a member may be given this role from the staff screens.
  bool get assignable => this != RoleKey.synapseTeam;

  static RoleKey fromValue(String? value) {
    for (final RoleKey k in RoleKey.values) {
      if (k.value == value) {
        return k;
      }
    }
    return RoleKey.receptionist;
  }
}
