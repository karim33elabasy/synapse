import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/features/patients/domain/entities/channel_consent.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_flag.dart';
import 'package:synapse/features/patients/domain/entities/patient_profile.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/repo/profile_repo.dart';

/// One live [PatientProfile] for a patient: the five profile streams merged. It emits
/// once every part has answered, then again whenever any part changes. The first failure
/// is passed on.
class WatchPatientProfileUsecase extends StreamUsecase<PatientProfile, String> {
  const WatchPatientProfileUsecase({required this.repo});

  final ProfileRepo repo;

  @override
  Stream<Either<Failure, PatientProfile>> call({required String params}) {
    late final StreamController<Either<Failure, PatientProfile>> out;
    final List<StreamSubscription<dynamic>> subs = <StreamSubscription<dynamic>>[];
    List<PatientAlert>? alerts;
    List<ContactFlag>? links;
    List<PatientFlag>? catalogue;
    List<ChannelConsent>? consents;
    Payer? payer;
    bool payerSeen = false;

    void emit() {
      if (alerts == null || links == null || catalogue == null || consents == null || !payerSeen) {
        return;
      }
      out.add(
        Right<Failure, PatientProfile>(
          PatientProfile(
            alerts: alerts!,
            flagLinks: links!,
            flagCatalogue: catalogue!,
            payer: payer,
            consents: consents!,
          ),
        ),
      );
    }

    void listen<T>(Stream<Either<Failure, T>> s, void Function(T) onData) {
      subs.add(
        s.listen((Either<Failure, T> r) {
          r.fold((Failure f) => out.add(Left<Failure, PatientProfile>(f)), (T v) {
            onData(v);
            emit();
          });
        }, onError: out.addError),
      );
    }

    out = StreamController<Either<Failure, PatientProfile>>(
      onListen: () {
        listen<List<PatientAlert>>(repo.watchAlerts(contactId: params), (v) => alerts = v);
        listen<List<ContactFlag>>(repo.watchFlagsOf(contactId: params), (v) => links = v);
        listen<List<PatientFlag>>(repo.watchFlagCatalogue(), (v) => catalogue = v);
        listen<List<ChannelConsent>>(repo.watchConsents(contactId: params), (v) => consents = v);
        listen<Payer?>(repo.watchPayer(contactId: params), (v) {
          payer = v;
          payerSeen = true;
        });
      },
      onCancel: () async {
        for (final StreamSubscription<dynamic> s in subs) {
          await s.cancel();
        }
      },
    );
    return out.stream;
  }
}
