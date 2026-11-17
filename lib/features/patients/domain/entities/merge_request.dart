import 'package:equatable/equatable.dart';

/// Which side's value a merged field takes.
enum MergeSide { survivor, merged }

/// A request to fold the newer duplicate patient into the older one.
class MergeRequest extends Equatable {
  const MergeRequest({
    required this.id,
    required this.a,
    required this.b,
    required this.choices,
    required this.reason,
    required this.deviceTs,
  });

  /// Worked out from the two ids, so asking twice is one merge.
  final String id;
  final String a;
  final String b;

  /// Field name to the side whose value is kept.
  final Map<String, MergeSide> choices;
  final String reason;
  final DateTime deviceTs;

  @override
  List<Object?> get props => <Object?>[id, a, b, choices, reason, deviceTs];
}
