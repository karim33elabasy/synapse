import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:phone_numbers_parser/phone_numbers_parser.dart' as pnp;
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/tables.dart';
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
  ClinicRulesWatcher({required this.watchClinicRules, this.db});

  final WatchClinicRulesUsecase watchClinicRules;

  /// For this PC's branch country (phase 3, review A item 1); null in tests.
  final AppDatabase? db;
  StreamSubscription<Either<Failure, ClinicRules>>? _sub;
  StreamSubscription<List<DbRow>>? _branchSub;

  /// `branches.country` of this PC's branch; null = the clinic's country.
  String? _branchCountry;

  /// The branch of this PC (registered device), its country.
  static const String _branchCountrySql =
      'SELECT b.country AS country FROM ${Tables.branches} b '
      'WHERE b.id = (SELECT r.branch_id FROM ${Tables.deviceRegistration} r LIMIT 1)';

  /// The last rules seen; the defaults until the clinic row arrives.
  ClinicRules current = const ClinicRules();

  void start() {
    _sub ??= watchClinicRules(params: const NoParams()).listen((Either<Failure, ClinicRules> r) {
      r.fold((_) {}, apply);
    });
    _branchSub ??= db?.watch(_branchCountrySql).listen((List<DbRow> rows) {
      final Object? c = rows.isEmpty ? null : rows.first['country'];
      _branchCountry = c is String && c.length == 2 ? c : null;
      _applyPhoneRegion();
    }, onError: (Object _) {});
  }

  /// A number typed without a code is read in the branch's country, else the clinic's (an EG clinic may have a
  /// branch in SA).
  void _applyPhoneRegion() {
    final String? b = _branchCountry;
    final bool known = b != null && pnp.IsoCode.values.any((pnp.IsoCode i) => i.name == b);
    PhoneUtil.clinicRegion = known ? b : CountryProfile.of(current.country).code;
  }

  void apply(ClinicRules rules) {
    current = rules;
    _applyPhoneRegion();
    TimeInput.use24h = rules.use24h;
    ClinicTime.clinicZone = rules.timezone;
  }

  Future<void> stop() async {
    await _sub?.cancel();
    _sub = null;
    await _branchSub?.cancel();
    _branchSub = null;
  }
}
