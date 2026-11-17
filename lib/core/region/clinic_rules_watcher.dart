import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/country_profile.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/utils/time_input.dart';

/// Keeps the app-wide helpers in step with the clinic's rules: the phone region and the clock
/// (specs/004 T021). Started once at app start.
class ClinicRulesWatcher {
  ClinicRulesWatcher({required this.watchClinicRules});

  final WatchClinicRulesUsecase watchClinicRules;
  StreamSubscription<Either<Failure, ClinicRules>>? _sub;

  /// The last rules seen; the defaults until the clinic row arrives.
  ClinicRules current = const ClinicRules();

  void start() {
    _sub ??= watchClinicRules(params: const NoParams()).listen((Either<Failure, ClinicRules> r) {
      r.fold((_) {}, apply);
    });
  }

  void apply(ClinicRules rules) {
    current = rules;
    PhoneUtil.clinicRegion = CountryProfile.of(rules.country).code;
    TimeInput.use24h = rules.use24h;
    ClinicTime.clinicZone = rules.timezone;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
  }
}
