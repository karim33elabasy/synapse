import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/features/patients/data/datasources/local_patients_datasource.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/patients/data/repo/patients_repo_impl.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';

import 'test_database.dart';

/// Real database + real patients data source and repository.
class PatientsHarness {
  PatientsHarness._(this.t, this.numbering, this.ds, this.repo);

  final TestDatabase t;
  final NumberingService numbering;
  final LocalPatientsDatasource ds;
  final PatientsRepoImpl repo;

  static Future<PatientsHarness> open() async {
    final TestDatabase t = await TestDatabase.open();
    const TemporaryIdentity identity = TemporaryIdentity();
    final NumberingService numbering = NumberingService(
      db: t.db,
      identity: identity,
    );
    final LocalPatientsDatasource ds = LocalPatientsDatasource(
      db: t.db,
      identity: identity,
      clock: t.clock,
      numbering: numbering,
    );
    return PatientsHarness._(
      t,
      numbering,
      ds,
      PatientsRepoImpl(datasource: ds),
    );
  }

  Future<PatientModel> add(String name, String phone, {String? familyOf}) {
    return ds.registerPatient(
      params: RegisterPatientParams(
        fullName: name,
        phoneInput: phone,
        familyOfPatientId: familyOf,
      ),
    );
  }

  /// Moves the test clock so later rows sort after earlier ones.
  void tick([Duration by = const Duration(minutes: 1)]) =>
      t.clock.current = t.clock.current.add(by);

  Future<void> dispose() => t.dispose();
}
