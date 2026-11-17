import 'package:uuid/uuid.dart';

/// The same id on every PC for the same thing, so two PCs creating the same row write one row
/// (specs/003 research R9).
abstract class DeterministicId {
  static const Uuid _uuid = Uuid();

  static String of(String orgId, String key) => _uuid.v5(orgId, key);

  /// Fixed namespace for ids that must be the same on every clinic (specs/009 SC §7).
  static const String globalNamespace = '7b0e2a8c-0d9f-5c3e-9a41-0f9e5d6c0009';

  /// Id for a row that is not tied to one organisation, for example a merge ticket.
  static String global(String key) => _uuid.v5(globalNamespace, key);
}
