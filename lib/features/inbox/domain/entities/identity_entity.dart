import 'package:equatable/equatable.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';

/// How a person is known on WhatsApp (`channel_identities`): the number, whether it has
/// WhatsApp, and how the person answers.
class ChannelIdentityEntity extends Equatable {
  const ChannelIdentityEntity({
    required this.id,
    required this.address,
    this.profileName,
    this.contactId,
    this.waState = WaState.unknown,
    this.engagement = Engagement.unknown,
    this.permissionWithdrawn = false,
    this.readsKnown = false,
    this.medianReplySecs,
  });

  final String id;
  final String address;
  final String? profileName;
  final String? contactId;
  final WaState waState;
  final Engagement engagement;

  /// The person wrote "stop" or asked not to be messaged.
  final bool permissionWithdrawn;

  /// False until one read receipt was ever seen (read receipts may be off).
  final bool readsKnown;
  final int? medianReplySecs;

  @override
  List<Object?> get props => <Object?>[
    id,
    address,
    profileName,
    contactId,
    waState,
    engagement,
    permissionWithdrawn,
    readsKnown,
    medianReplySecs,
  ];
}
