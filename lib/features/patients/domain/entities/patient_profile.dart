import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';

/// Everything the profile adds on top of the patient row: alerts, flags, payer, consents.
class PatientProfile extends Equatable {
  const PatientProfile({
    this.alerts = const <PatientAlert>[],
    this.flagLinks = const <ContactFlag>[],
    this.flagCatalogue = const <PatientFlag>[],
    this.payer,
    this.consents = const <ChannelConsent>[],
  });

  final List<PatientAlert> alerts;
  final List<ContactFlag> flagLinks;
  final List<PatientFlag> flagCatalogue;
  final Payer? payer;
  final List<ChannelConsent> consents;

  /// The catalogue flags this patient carries, in catalogue order.
  List<PatientFlag> get flags {
    final Set<String> ids = flagLinks.map((ContactFlag l) => l.flagId).toSet();
    return flagCatalogue.where((PatientFlag f) => ids.contains(f.id)).toList();
  }

  @override
  List<Object?> get props => <Object?>[alerts, flagLinks, flagCatalogue, payer, consents];
}
