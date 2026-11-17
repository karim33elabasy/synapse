/// How a patient relates to the rest of the family. Stored as text in `contacts.family_role`.
enum FamilyRole {
  mother('mother'),
  father('father'),
  son('son'),
  daughter('daughter'),
  husband('husband'),
  wife('wife'),
  brother('brother'),
  sister('sister'),
  grandparent('grandparent'),
  grandchild('grandchild'),
  other('other');

  const FamilyRole(this.value);

  final String value;

  /// Unknown or empty text means "not set".
  static FamilyRole? fromValue(String? value) {
    for (final FamilyRole r in FamilyRole.values) {
      if (r.value == value) {
        return r;
      }
    }
    return null;
  }
}
