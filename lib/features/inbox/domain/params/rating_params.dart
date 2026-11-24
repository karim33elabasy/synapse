import 'package:equatable/equatable.dart';

/// A rating changed by hand (the change dialog): grade, service (one of the clinic's, or a general check-up, or
/// not clear), concerns and a short note.
class HandRatingParams extends Equatable {
  const HandRatingParams({
    required this.conversationId,
    required this.grade,
    this.itemId,
    this.serviceKey,
    this.concerns = 0,
    this.note,
  });

  final String conversationId;

  /// `hot`, `warm` or `cold`.
  final String grade;
  final String? itemId;

  /// `general_checkup` or `unclear` when [itemId] is null.
  final String? serviceKey;
  final int concerns;
  final String? note;

  static const int noteMax = 200;

  @override
  List<Object?> get props => <Object?>[conversationId, grade, itemId, serviceKey, concerns, note];
}
