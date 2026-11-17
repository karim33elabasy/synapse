import 'package:synapse/core/db/tables.dart';

/// A merged patient keeps pointing at the one it was folded into (`merged_into_id`). The
/// patient everyone opens is the root; its history is the root plus everything whose chain
/// ends at it.
abstract class ContactRoot {
  /// Chains are capped at 8 hops, the same cap the server enforces (P0010).
  static const int maxHops = 8;

  /// A sub-select that returns every patient id of the root. One parameter: the root id.
  /// Use it as `contact_id IN (${ContactRoot.ids})` and bind the root id once for each use.
  static const String ids =
      'WITH RECURSIVE chain(id, hops) AS ('
      'SELECT ?, 0 '
      'UNION '
      'SELECT c.id, chain.hops + 1 FROM ${Tables.contacts} c '
      'JOIN chain ON c.merged_into_id = chain.id WHERE chain.hops < $maxHops'
      ') SELECT id FROM chain';
}
