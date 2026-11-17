import 'package:synapse/core/region/national_id_check.dart';

/// A candidate row for the duplicate-ID warning.
class IdCandidate {
  const IdCandidate({
    required this.id,
    required this.nationalId,
    this.mergedIntoId,
    this.isDeleted = false,
  });
  final String id;
  final String? nationalId;
  final String? mergedIntoId;
  final bool isDeleted;
}

/// Warn-only: other live, not-merged contacts holding the same normalised ID.
abstract class DuplicateIdRule {
  static List<IdCandidate> matches(
    String? nationalId,
    Iterable<IdCandidate> rows, {
    String? excludeId,
  }) {
    final String key = NationalIdCheck.normalise(nationalId ?? '');
    if (key.isEmpty) {
      return const <IdCandidate>[];
    }
    return <IdCandidate>[
      for (final IdCandidate r in rows)
        if (r.id != excludeId &&
            !r.isDeleted &&
            r.mergedIntoId == null &&
            NationalIdCheck.normalise(r.nationalId ?? '') == key)
          r,
    ];
  }
}
