import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/features/patients/data/datasources/local_leads_datasource.dart';
import 'package:synapse/features/patients/data/models/patient_model.dart';
import 'package:synapse/features/patients/data/repo/leads_repo_impl.dart';
import 'package:synapse/features/patients/domain/entities/lead_match.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/usecases/lead_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/lead_match_cubit.dart';

import '../../helpers/patients_harness.dart';

/// T032: the register sheet's lead check. The same phone as a lead links them on save; with no
/// phone match, leads of the last 30 days with a similar name are offered (at most three).
void main() {
  late PatientsHarness h;
  late LeadMatchCubit cubit;

  Future<void> lead(String id, String name, String phone, Duration ago) => h.t.db.writeTransaction(
    (DbTransaction tx) => tx.executeLocal(
      'INSERT INTO contacts (id, code, full_name, phone_e164, lifecycle, source, created_at) '
      "VALUES (?, ?, ?, ?, 'lead', 'whatsapp', ?)",
      <Object?>[id, 'WA-$id', name, phone, h.t.clock.now().subtract(ago).toUtc().toIso8601String()],
    ),
  );

  setUp(() async {
    h = await PatientsHarness.open();
    final LeadsRepoImpl repo = LeadsRepoImpl(
      local: LocalLeadsDatasource(db: h.t.db, clock: h.t.clock),
    );
    cubit = LeadMatchCubit(
      findLeadOnPhoneUsecase: FindLeadOnPhoneUsecase(repo: repo),
      similarLeadsUsecase: SimilarLeadsUsecase(repo: repo),
    );
    await lead('l1', 'Sara Ibrahim', '+201005550142', const Duration(days: 2));
    await lead('l2', 'Sarah Ibrahim', '+201005550143', const Duration(days: 40));
    await lead('l3', 'Omar Sherif', '+201005550199', const Duration(hours: 3));
  });
  tearDown(() async {
    await cubit.close();
    await h.dispose();
  });

  test('the same phone as a lead: offered as the link, and not asked as "same person?"', () async {
    final LeadMatch? found = await cubit.lookUpPhone('01005550142');
    expect(found?.id, 'l1');
    expect(cubit.state.onPhone?.name, 'Sara Ibrahim');
    expect(found?.wroteAt, isNotNull);
    // The phone-matches panel ("same person, or family?") is for patients only.
    expect(await h.ds.findByPhone(phone: PhoneUtil.parse('01005550142')!), isEmpty);

    // Saving links them in the same change as the registration.
    final PatientModel p = await h.ds.registerPatient(
      params: const RegisterPatientParams(
        fullName: 'Sara Ibrahim',
        phoneInput: '01005550142',
        linkLeadId: 'l1',
      ),
    );
    final List<DbRow> links = await h.t.db.getAll('SELECT lead_id, patient_id FROM lead_links');
    expect(links, <DbRow>[
      <String, Object?>{'lead_id': 'l1', 'patient_id': p.id},
    ]);
    // A lead being linked is not offered again.
    expect(await cubit.lookUpPhone('01005550142'), isNull);
  });

  test('no phone match: leads of the last 30 days with a similar name, best first', () async {
    expect(await cubit.lookUpPhone('01001112223'), isNull);
    final List<LeadMatch> found = await cubit.similar('sara  ibrahim');
    // Sarah Ibrahim wrote 40 days ago: too long ago. Omar is not similar.
    expect(found.map((LeadMatch l) => l.id), <String>['l1']);
    expect(cubit.state.asking, isTrue);

    cubit.decline();
    expect(cubit.state.asking, isFalse, reason: '"No": saved without a link');

    cubit.nameChanged();
    expect(cubit.state.candidates, isEmpty, reason: 'a new name is asked about again');
    expect(await cubit.similar('Mona Hassan'), isEmpty);
  });
}
