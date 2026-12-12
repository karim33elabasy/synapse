import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/features/patients/domain/entities/patient_history_entry_entity.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_side_sections.dart';

import '../../../helpers/pump_app.dart';

class _Uc extends Fake implements WatchPatientHistoryUsecase {
  _Uc(this.rows);
  final List<PatientHistoryEntryEntity> rows;

  @override
  Stream<Either<Failure, List<PatientHistoryEntryEntity>>> call({required String params}) =>
      Stream<Either<Failure, List<PatientHistoryEntryEntity>>>.value(
        Right<Failure, List<PatientHistoryEntryEntity>>(rows),
      );
}

/// F51: a "details changed" line names the fields, old to new, and who changed them.
void main() {
  testWidgets('history lines show the changes and the member', (WidgetTester tester) async {
    final WatchHistoryCubit cubit = WatchHistoryCubit(
      watchPatientHistoryUsecase: _Uc(<PatientHistoryEntryEntity>[
        PatientHistoryEntryEntity(
          id: 'e2',
          type: PatientHistoryType.detailsChanged,
          occurredAt: DateTime.utc(2026, 12, 10, 10),
          changedFields: const <String>['full_name', 'national_id'],
          changes: const <PatientFieldChange>[
            PatientFieldChange(field: 'full_name', from: 'Ahmd', to: 'Ahmed'),
            PatientFieldChange(field: 'national_id', from: '1', to: '2'),
          ],
          actorName: 'Sara',
        ),
        PatientHistoryEntryEntity(
          id: 'e1',
          type: PatientHistoryType.registered,
          occurredAt: DateTime.utc(2026, 12, 9),
        ),
      ]),
    )..watch('p1');
    addTearDown(cubit.close);
    await pumpTranslatedComponent(
      tester,
      BlocProvider<WatchHistoryCubit>.value(
        value: cubit,
        child: const Material(child: SingleChildScrollView(child: PatientHistorySection())),
      ),
      size: const Size(600, 800),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Name: Ahmd → Ahmed'), findsOneWidget);
    expect(find.text('National ID'), findsOneWidget, reason: 'named, value never shown');
    expect(find.textContaining('→ 2'), findsNothing);
    expect(find.text('by Sara'), findsOneWidget);
  });
}
