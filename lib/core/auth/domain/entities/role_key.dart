/// The two fixed roles of slice 002. An unknown value reads as the least powerful role.
enum RoleKey {
  owner('owner'),
  receptionist('receptionist');

  const RoleKey(this.value);

  final String value;

  static RoleKey fromValue(String? value) {
    for (final RoleKey k in RoleKey.values) {
      if (k.value == value) {
        return k;
      }
    }
    return RoleKey.receptionist;
  }
}
