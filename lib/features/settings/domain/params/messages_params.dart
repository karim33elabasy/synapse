import 'package:equatable/equatable.dart';

/// The reply limit and the manual daily limit of connection [connectionId], as typed.
class SaveMessageLimitsParams extends Equatable {
  const SaveMessageLimitsParams({
    required this.connectionId,
    required this.replyLimitMinutes,
    required this.manualDailyLimit,
  });

  final String connectionId;

  /// Null when what was typed is not a number.
  final int? replyLimitMinutes;
  final int? manualDailyLimit;

  @override
  List<Object?> get props => <Object?>[connectionId, replyLimitMinutes, manualDailyLimit];
}

/// The member's own "Tell me about new messages" switch.
class SetMessageNoticesParams extends Equatable {
  const SetMessageNoticesParams({required this.memberId, required this.on});

  final String memberId;
  final bool on;

  @override
  List<Object?> get props => <Object?>[memberId, on];
}

/// "Send a test" to [to] on connection [connectionId] (the Synapse team only).
class SendTestMessageParams extends Equatable {
  const SendTestMessageParams({required this.connectionId, required this.to});

  final String connectionId;
  final String to;

  @override
  List<Object?> get props => <Object?>[connectionId, to];
}
