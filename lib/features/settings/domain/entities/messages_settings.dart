import 'package:equatable/equatable.dart';

/// Where the clinic's WhatsApp connection stands (`channel_connections.status`).
enum MessagesConnectionState {
  notConnected('not_connected'),
  connected('connected'),
  broken('broken');

  const MessagesConnectionState(this.value);

  final String value;

  /// An unknown value reads as not connected.
  static MessagesConnectionState fromValue(String? value) {
    for (final MessagesConnectionState s in values) {
      if (s.value == value) {
        return s;
      }
    }
    return MessagesConnectionState.notConnected;
  }
}

/// The number's quality as Meta reports it.
enum MessagesQuality {
  high,
  medium,
  low;

  /// Meta says GREEN/YELLOW/RED (or high/medium/low); null when not read yet.
  static MessagesQuality? fromValue(String? value) {
    switch ((value ?? '').toLowerCase()) {
      case 'green':
      case 'high':
        return MessagesQuality.high;
      case 'yellow':
      case 'medium':
        return MessagesQuality.medium;
      case 'red':
      case 'low':
        return MessagesQuality.low;
    }
    return null;
  }
}

/// The clinic's WhatsApp connection as this PC holds it (synced; no secret in it), specs/016 T019.
class MessagesConnection extends Equatable {
  const MessagesConnection({
    required this.id,
    this.state = MessagesConnectionState.notConnected,
    this.displayPhone,
    this.quality,
    this.messagingLimit,
    this.tokenExpiresAt,
    this.freeServiceUsed,
    this.replyLimitMinutes = MessagesLimits.replyDefault,
    this.manualDailyLimit = MessagesLimits.manualDefault,
    this.verifiedName,
    this.clinicName,
  });

  final String id;
  final MessagesConnectionState state;
  final String? displayPhone;
  final MessagesQuality? quality;

  /// Meta's tier, as text (for example `TIER_1K`).
  final String? messagingLimit;
  final DateTime? tokenExpiresAt;

  /// Free service messages used this month.
  final int? freeServiceUsed;
  final int replyLimitMinutes;
  final int manualDailyLimit;

  /// The business name Meta verified for the WhatsApp number (null until it has synced).
  final String? verifiedName;

  /// The clinic's own name, to compare with [verifiedName].
  final String? clinicName;

  /// Meta's free test numbers are American (+1 555…): patients cannot message one, so a clinic
  /// connected to it receives nothing from real patients.
  bool get isTestNumber {
    final String digits = (displayPhone ?? '').replaceAll(RegExp(r'\D'), '');
    return digits.startsWith('1555');
  }

  @override
  List<Object?> get props => <Object?>[
    id,
    state,
    displayPhone,
    quality,
    messagingLimit,
    tokenExpiresAt,
    freeServiceUsed,
    replyLimitMinutes,
    manualDailyLimit,
    verifiedName,
    clinicName,
  ];
}

/// The clinic's Messenger or Instagram connection (Settings › Messages › Facebook & Instagram).
class MetaChannel extends Equatable {
  const MetaChannel({
    required this.channel,
    this.connected = false,
    this.name,
    this.error,
    this.clinicName,
  });

  /// `messenger` or `instagram`.
  final String channel;
  final bool connected;

  /// The Page's name, or the Instagram `@username`.
  final String? name;

  /// Why the last connect did not work, as the server wrote it (`subscribe:pages_messaging`).
  final String? error;

  /// The clinic's own name, to compare with the Page's [name].
  final String? clinicName;

  /// The permission Meta named in [error], or null.
  String? get missingPermission {
    final String e = error ?? '';
    final int i = e.indexOf(':');
    final String p = i < 0 ? '' : e.substring(i + 1);
    return RegExp(r'^[a-z_]+$').hasMatch(p) && p.contains('_') ? p : null;
  }

  @override
  List<Object?> get props => <Object?>[channel, connected, name, error, clinicName];
}

/// The allowed ranges of the two limits a device may change (data-model.md).
abstract class MessagesLimits {
  static const int replyDefault = 30;
  static const int replyMin = 5;
  static const int replyMax = 1440;
  static const int manualDefault = 50;
  static const int manualMin = 0;
  static const int manualMax = 500;
}

/// Field names of the limits form, for validation failures.
abstract class MessagesFields {
  static const String replyLimit = 'reply_limit_minutes';
  static const String manualLimit = 'manual_daily_limit';
}
