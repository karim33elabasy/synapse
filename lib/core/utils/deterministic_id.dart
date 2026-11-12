import 'package:uuid/uuid.dart';

/// The same id on every PC for the same thing, so two PCs creating the same row write one row
/// (specs/003 research R9).
abstract class DeterministicId {
  static const Uuid _uuid = Uuid();

  static String of(String orgId, String key) => _uuid.v5(orgId, key);
}
