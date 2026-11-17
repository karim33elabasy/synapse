import 'package:equatable/equatable.dart';

enum ConsentChannel {
  whatsapp('whatsapp'),
  sms('sms'),
  call('call'),
  email('email');

  const ConsentChannel(this.value);

  final String value;

  static ConsentChannel? fromValue(String? value) {
    for (final ConsentChannel c in ConsentChannel.values) {
      if (c.value == value) {
        return c;
      }
    }
    return null;
  }
}

enum ConsentStatus {
  unknown('unknown'),
  agreed('agreed'),
  refused('refused');

  const ConsentStatus(this.value);

  final String value;

  static ConsentStatus fromValue(String? value) {
    for (final ConsentStatus s in ConsentStatus.values) {
      if (s.value == value) {
        return s;
      }
    }
    return ConsentStatus.unknown;
  }
}

enum ConsentSource {
  desk('desk'),
  phoneCall('phone_call'),
  paperForm('paper_form'),
  patientRequest('patient_request');

  const ConsentSource(this.value);

  final String value;

  static ConsentSource fromValue(String? value) {
    for (final ConsentSource s in ConsentSource.values) {
      if (s.value == value) {
        return s;
      }
    }
    return ConsentSource.desk;
  }
}

/// Consent belongs to the address (a phone or an email), not to the person, because a family
/// often shares one phone.
class ChannelConsent extends Equatable {
  const ChannelConsent({
    required this.id,
    required this.channel,
    required this.address,
    required this.status,
    required this.source,
    required this.changedAt,
    this.changedBy,
  });

  final String id;
  final ConsentChannel channel;

  /// E.164 phone, or lower-cased email.
  final String address;
  final ConsentStatus status;
  final ConsentSource source;
  final DateTime changedAt;
  final String? changedBy;

  @override
  List<Object?> get props => <Object?>[id, channel, address, status, source, changedAt, changedBy];
}

/// One append-only row of the consent history.
class ConsentChange extends Equatable {
  const ConsentChange({
    required this.id,
    required this.consentId,
    required this.contactId,
    required this.fromStatus,
    required this.toStatus,
    required this.source,
    required this.at,
    this.actorId,
  });

  final String id;
  final String consentId;
  final String contactId;
  final ConsentStatus fromStatus;
  final ConsentStatus toStatus;
  final ConsentSource source;
  final DateTime at;
  final String? actorId;

  @override
  List<Object?> get props => <Object?>[
    id,
    consentId,
    contactId,
    fromStatus,
    toStatus,
    source,
    at,
    actorId,
  ];
}
