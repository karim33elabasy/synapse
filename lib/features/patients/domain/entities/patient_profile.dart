import 'package:equatable/equatable.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';

/// Everything the profile adds on top of the patient row: alerts, payer, consents. Tags are the
/// tags feature's (`PersonTagsCubit`).
class PatientProfile extends Equatable {
  const PatientProfile({
    this.alerts = const <PatientAlert>[],
    this.payer,
    this.consents = const <ChannelConsent>[],
  });

  final List<PatientAlert> alerts;
  final Payer? payer;
  final List<ChannelConsent> consents;

  @override
  List<Object?> get props => <Object?>[alerts, payer, consents];
}
