import 'package:equatable/equatable.dart';

/// A lead (someone who wrote to the clinic and is not a patient yet) who may be the person being
/// registered at the desk (specs/016 US2).
class LeadMatch extends Equatable {
  const LeadMatch({required this.id, required this.name, required this.phone, this.wroteAt});

  final String id;
  final String name;

  /// E.164; empty when WhatsApp hid the number.
  final String phone;

  /// When they last wrote (or, for a member who does not see the Inbox, when the lead was made).
  final DateTime? wroteAt;

  @override
  List<Object?> get props => <Object?>[id, name, phone, wroteAt];
}
