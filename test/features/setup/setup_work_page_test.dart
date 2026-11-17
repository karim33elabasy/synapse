import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/db/tables.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/region/policy_resolver.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/presentation/setup_work_page.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/test_database.dart';

class _FakeRepo implements PolicyRepository {
  final StreamController<List<PolicyRow>> rows = StreamController<List<PolicyRow>>.broadcast();
  final List<Map<String, Object?>> calls = <Map<String, Object?>>[];

  @override
  Stream<List<PolicyRow>> watchRows() => rows.stream;

  @override
  Stream<BookingSettings> watchFor({required String? branchId, required String doctorId}) =>
      const Stream<BookingSettings>.empty();

  @override
  Future<Either<Failure, int>> set({
    required PolicyLevel level,
    String? branchId,
    String? departmentId,
    String? doctorId,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
    List<String>? applyIds,
  }) async {
    calls.add(<String, Object?>{'level': level, 'key': key, 'value': value});
    return const Right<Failure, int>(1);
  }

  @override
  Future<Either<Failure, int>> setForBranches({
    required List<String> branchIds,
    required PolicyKey key,
    required Object? value,
    ApplyDown applyDown = ApplyDown.none,
  }) async => const Right<Failure, int>(0);
}

ValueKey<String> _k(String s) => ValueKey<String>(s);

void main() {
  late TestDatabase t;
  late _FakeRepo repo;
  late BookingPoliciesCubit cubit;
  late BookingPoliciesCubit scoped;

  setUp(() async {
    t = await TestDatabase.open();
    await t.db.writeTransaction((tx) async {
      await tx.executeLocal(
        "INSERT INTO ${Tables.branches} (id, org_id, name, is_active) VALUES ('b1','o','Main',1)",
      );
    });
    repo = _FakeRepo();
    cubit = BookingPoliciesCubit(repo: repo, db: t.db);
    await cubit.stream.firstWhere((BookingPoliciesState s) => !s.loading);
    scoped = BookingPoliciesCubit(repo: repo, db: t.db, branchScope: const <String>['b1']);
    await scoped.stream.firstWhere((BookingPoliciesState s) => !s.loading);
  });

  tearDown(() async {
    await cubit.close();
    await scoped.close();
    await repo.rows.close();
    await t.dispose();
  });

  Future<void> pump(WidgetTester tester, BookingPoliciesCubit cubit, SetupAccess access) =>
      pumpComponent(
        tester,
        BlocProvider<BookingPoliciesCubit>.value(
          value: cubit,
          child: SingleChildScrollView(child: SetupWorkPage(access: access)),
        ),
        size: const Size(1366, 900),
      );

  testWidgets(
    'who records the visit starts on the recommended answer and saves for the whole clinic',
    (WidgetTester tester) async {
      await pump(tester, cubit, const SetupAccess());
      await tester.pumpAndSettle();

      // Both policy questions are there, each with its info icon; without translations the
      // recommended answer shows the key of "{} (recommended)".
      expect(find.byKey(_k('setup_work_mode')), findsOneWidget);
      expect(find.byKey(_k('setup_policy')), findsOneWidget);
      expect(find.byType(AppInfoTip), findsNWidgets(2));
      expect(find.text('setup.wizard.recommended'), findsWidgets);

      await tester.tap(find.byKey(_k('segment_doctor_records')));
      await tester.pumpAndSettle();
      expect(repo.calls, <Map<String, Object?>>[
        <String, Object?>{
          'level': PolicyLevel.institution,
          'key': PolicyKey.workMode,
          'value': 'doctor_records',
        },
      ]);
      // Choosing the answer already in force saves nothing.
      await tester.tap(find.byKey(_k('segment_reception_all')));
      await tester.pumpAndSettle();
      expect(repo.calls.length, 1);
    },
  );

  testWidgets('a member limited to some branches is not asked the clinic-wide questions', (
    WidgetTester tester,
  ) async {
    await pump(tester, scoped, const SetupAccess(clinic: false));
    await tester.pumpAndSettle();
    expect(find.byKey(_k('setup_work_mode')), findsNothing);
    expect(find.byKey(_k('setup_policy')), findsNothing);
  });
}
