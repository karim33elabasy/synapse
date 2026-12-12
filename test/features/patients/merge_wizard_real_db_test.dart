import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/db/database_opener.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/patients/data/datasources/local_merge_datasource.dart';
import 'package:synapse/features/patients/data/repo/merge_repo_impl.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/usecases/merge_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/patients/presentation/manager/merge_cubits.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/merge_patients_dialog.dart';

import '../../helpers/fake_clock.dart';
import '../../helpers/fake_patients.dart';
import '../../helpers/in_memory_secure_store.dart';
import '../../helpers/pump_app.dart';

/// F70: the wizard must reach its confirm step (3) when both patients have visits, invoices, payments
/// and appointments in the real local database (it used to stop at step 2 with a storage error).
bool _enabled(WidgetTester tester, Finder f) =>
    f.evaluate().isNotEmpty && tester.widget<AppButton>(f).onPressed != null;

void main() {
  testWidgets('step 2 loads the preview and step 3 opens, with real rows', (
    WidgetTester tester,
  ) async {
    final FakePatientsRepo repo = FakePatientsRepo(FakeClockService(DateTime.utc(2026, 11, 11, 9)));
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'Mona Ali', phoneInput: '01555555555'),
    );
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'Mona Aly', phoneInput: '01555555556'),
    );
    final PatientEntity first = repo.patients.first;
    final PatientEntity second = repo.patients.last;

    late Directory dir;
    late AppDatabase db;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('synapse_wizard_');
      db = await DatabaseOpener.openAt(
        path: '${dir.path}/synapse.db',
        secureStore: InMemorySecureStore(),
        identity: const TemporaryIdentity(),
        clock: const SystemClockService(),
      );
      Future<void> put(String table, Map<String, Object?> row) => db.writeTransaction(
        (DbTransaction tx) => tx.executeLocal(
          'INSERT INTO $table (${row.keys.join(', ')}) VALUES (${row.keys.map((_) => '?').join(', ')})',
          row.values.toList(),
        ),
      );
      for (final PatientEntity p in <PatientEntity>[first, second]) {
        await put(Tables.contacts, <String, Object?>{
          'id': p.id,
          'full_name': p.fullName,
          'created_at': p == first ? '2026-01-01T00:00:00Z' : '2026-02-01T00:00:00Z',
        });
        await put(Tables.visits, <String, Object?>{'id': 'v${p.id}', 'contact_id': p.id});
        await put(Tables.invoices, <String, Object?>{'id': 'i${p.id}', 'contact_id': p.id});
        await put(Tables.payments, <String, Object?>{'id': 'p${p.id}', 'contact_id': p.id});
        await put(Tables.appointments, <String, Object?>{'id': 'a${p.id}', 'contact_id': p.id});
      }
    });
    addTearDown(() async {
      await tester.runAsync(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
    });

    final MergeRepoImpl mergeRepo = MergeRepoImpl(
      datasource: LocalMergeDatasource(
        db: db,
        identity: const TemporaryIdentity(),
        clock: const SystemClockService(),
      ),
    );
    await pumpComponent(
      tester,
      MultiBlocProvider(
        providers: <BlocProvider<dynamic>>[
          BlocProvider<MergePreviewCubit>(
            create: (_) =>
                MergePreviewCubit(previewMergeUsecase: PreviewMergeUsecase(repo: mergeRepo)),
          ),
          BlocProvider<MergeCubit>(
            create: (_) => MergeCubit(mergePatientsUsecase: MergePatientsUsecase(repo: mergeRepo)),
          ),
          BlocProvider<WatchPatientsCubit>(
            create: (_) =>
                WatchPatientsCubit(watchPatientsUsecase: WatchPatientsUsecase(repo: repo), limit: 6)
                  ..watch(),
          ),
        ],
        child: MergePatientsSheet(patientId: first.id),
      ),
      size: const Size(900, 900),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey<String>('merge_pick_${second.id}')));
    final Finder next = find.byKey(const ValueKey<String>('merge_next'));
    // The preview comes from the real database: give its isolate real time, then draw.
    for (int i = 0; i < 30 && !_enabled(tester, next); i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(
      _enabled(tester, next),
      isTrue,
      reason: 'step 2 must load the comparison from the local database, not show a storage error',
    );
    await tester.tap(next);
    for (int i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const ValueKey<String>('merge_confirm')), findsOneWidget);
  });
}
