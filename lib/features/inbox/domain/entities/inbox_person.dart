import 'package:equatable/equatable.dart';
import 'package:synapse/features/inbox/domain/entities/ad_touch_entity.dart';
import 'package:synapse/features/inbox/domain/entities/identity_entity.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';

/// One tag on a person (`contact_tags` with its `tags` row).
class PersonTag extends Equatable {
  const PersonTag({
    required this.tagId,
    required this.nameEn,
    this.nameAr,
    this.colorIndex,
    this.expiresAt,
  });

  final String tagId;
  final String nameEn;
  final String? nameAr;
  final int? colorIndex;

  /// A temporary tag ends then.
  final DateTime? expiresAt;

  String nameIn(String languageCode) =>
      languageCode == 'ar' ? ((nameAr ?? '').isEmpty ? nameEn : nameAr!) : nameEn;

  @override
  List<Object?> get props => <Object?>[tagId, nameEn, nameAr, colorIndex, expiresAt];
}

/// A tag the picker offers (`tags`, not archived, not computed).
class TagChoice extends Equatable {
  const TagChoice({
    required this.id,
    required this.nameEn,
    this.nameAr,
    this.colorIndex,
    this.ownerSynapse = false,
    this.system = false,
    this.temporaryDays,
    this.recent = false,
    this.peopleCount = 0,
  });

  final String id;
  final String nameEn;
  final String? nameAr;
  final int? colorIndex;

  /// Shipped by Synapse (listed after the clinic's own tags).
  final bool ownerSynapse;

  /// Added by the system only: shown, never picked.
  final bool system;

  /// Days a temporary tag lasts; null for a normal tag.
  final int? temporaryDays;

  /// Added by this PC in the last 30 days.
  final bool recent;
  final int peopleCount;

  String nameIn(String languageCode) =>
      languageCode == 'ar' ? ((nameAr ?? '').isEmpty ? nameEn : nameAr!) : nameEn;

  @override
  List<Object?> get props => <Object?>[
    id,
    nameEn,
    nameAr,
    colorIndex,
    ownerSynapse,
    system,
    temporaryDays,
    recent,
    peopleCount,
  ];
}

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
    this.tags = const <PersonTag>[],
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
  final List<PersonTag> tags;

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
