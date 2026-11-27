import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/features/patients/domain/entities/merge_preview.dart';
import 'package:synapse/features/patients/domain/entities/merge_request.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/params/register_patient_params.dart';
import 'package:synapse/features/patients/domain/repo/merge_repo.dart';
import 'package:synapse/features/patients/domain/rules/merge_rule.dart';
import 'package:synapse/features/patients/domain/usecases/merge_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/patients/presentation/manager/merge_cubits.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/merge_patients_dialog.dart';

import '../../helpers/fake_clock.dart';
import '../../helpers/fake_patients.dart';
import '../../helpers/pump_app.dart';

class _FakeMergeRepo implements MergeRepo {
  _FakeMergeRepo(this.repo, this.blockers);
  final FakePatientsRepo repo;
  final List<MergeBlocker> blockers;
  MergeRequest? merged;

  @override
  Future<Either<Failure, MergePreview>> preview({required String a, required String b}) async {
    PatientEntity find(String id) => repo.patients.firstWhere((PatientEntity p) => p.id == id);
    return Right<Failure, MergePreview>(
      MergePreview(
        survivor: find(a),
        merged: find(b),
        fields: const <MergeField>[],
        blockers: blockers,
        survivorCounts: const MergeCounts(),
        mergedCounts: const MergeCounts(),
      ),
    );
  }

  @override
  Future<Either<Failure, Unit>> merge({required MergeRequest request}) async {
    merged = request;
    return const Right<Failure, Unit>(unit);
  }
}

void main() {
  late FakePatientsRepo repo;
  late String firstId;
  late String secondId;

  setUp(() async {
    repo = FakePatientsRepo(FakeClockService(DateTime.utc(2026, 11, 11, 9)));
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'Mona Ali', phoneInput: '01555555555'),
    );
    await repo.registerPatient(
      params: const RegisterPatientParams(fullName: 'Mona Aly', phoneInput: '01555555556'),
    );
    firstId = repo.patients.first.id;
    secondId = repo.patients.last.id;
  });

  Future<void> pumpSheet(WidgetTester tester, List<MergeBlocker> blockers) async {
    final _FakeMergeRepo mergeRepo = _FakeMergeRepo(repo, blockers);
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
        child: MergePatientsSheet(patientId: firstId),
      ),
      size: const Size(900, 900),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ValueKey<String>('merge_pick_$secondId')));
    await tester.pumpAndSettle();
  }

  bool enabled(WidgetTester tester, String key) =>
      tester.widget<AppButton>(find.byKey(ValueKey<String>(key))).onPressed != null;

  testWidgets('an open ticket blocks the merge and says why', (WidgetTester tester) async {
    await pumpSheet(tester, <MergeBlocker>[
      MergeBlocker(MergeBlockerKind.openTicket, patientId: secondId),
    ]);
    expect(find.text(PatientsStrings.mergeTicketOpen), findsOneWidget);
    expect(enabled(tester, 'merge_next'), isFalse);
  });

  testWidgets('confirm stays disabled until a reason and the word are typed', (
    WidgetTester tester,
  ) async {
    await pumpSheet(tester, const <MergeBlocker>[]);
    expect(enabled(tester, 'merge_next'), isTrue);
    await tester.tap(find.byKey(const ValueKey<String>('merge_next')));
    await tester.pumpAndSettle();
    expect(enabled(tester, 'merge_confirm'), isFalse);
    Future<void> type(String key, String text) async {
      await tester.enterText(
        find.descendant(of: find.byKey(ValueKey<String>(key)), matching: find.byType(EditableText)),
        text,
      );
      await tester.pumpAndSettle();
    }

    await type('merge_confirm_text', PatientsStrings.mergeConfirmWord);
    // The reason is required (review A item 15).
    expect(enabled(tester, 'merge_confirm'), isFalse);
    await type('merge_reason', 'registered twice');
    expect(enabled(tester, 'merge_confirm'), isTrue);
  });
}
