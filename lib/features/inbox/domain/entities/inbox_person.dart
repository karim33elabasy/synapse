import 'package:equatable/equatable.dart';
import 'package:synapse/features/inbox/domain/entities/ad_touch_entity.dart';
import 'package:synapse/features/inbox/domain/entities/identity_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';

/// The person of a conversation, for the person pane.
class InboxPerson extends Equatable {
  const InboxPerson({
    required this.contactId,
    required this.name,
    required this.phone,
    this.code,
    this.isLead = false,
    this.temperature,
    this.doNotMessage = false,
    this.identity,
    this.firstTouch,
    this.tags = const <PersonTagEntity>[],
    this.lastVisit,
    this.nextAppointment,
    this.linkWaiting = false,
  });

  final String contactId;
  final String name;
  final String phone;
  final String? code;
  final bool isLead;
  final InboxTemperature? temperature;
  final bool doNotMessage;
  final ChannelIdentityEntity? identity;
  final AdTouchEntity? firstTouch;

  /// Stored tags (clinic's first); the pane shows engagement and where they came from itself.
  final List<PersonTagEntity> tags;

  /// The last visit's day (`yyyy-MM-dd`); null when none.
  final String? lastVisit;

  /// The next booked appointment's day; null when none.
  final String? nextAppointment;

  /// A lead linked to a patient on this PC; the link reaches the clinic once online.
  final bool linkWaiting;

  Engagement get engagement => identity?.engagement ?? Engagement.unknown;

  @override
  List<Object?> get props => <Object?>[
    contactId,
    name,
    phone,
    code,
    isLead,
    temperature,
    doNotMessage,
    identity,
    firstTouch,
    tags,
    lastVisit,
    nextAppointment,
    linkWaiting,
  ];
}

/// Someone who shares the number of a conversation ("Who is writing?").
class SharedPerson extends Equatable {
  const SharedPerson({required this.id, required this.name, this.code});

  final String id;
  final String name;
  final String? code;

  @override
  List<Object?> get props => <Object?>[id, name, code];
}
