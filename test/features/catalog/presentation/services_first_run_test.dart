import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';
import 'package:synapse/features/catalog/presentation/catalog_screen.dart';
import 'package:synapse/features/catalog/presentation/manager/catalog_list_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';

import '../../../helpers/fake_catalog.dart';
import '../../../helpers/pump_app.dart';

/// Services and prices on a clinic with nothing yet: no layout error (the old screen froze here),
/// and "Add my own specialty" opens the specialty form.
void main() {
  testWidgets('first run offers a ready list or an own specialty', (WidgetTester tester) async {
    final FakeCatalogRepo repo = FakeCatalogRepo();
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (BuildContext _, GoRouterState _) => Material(
            child: BlocProvider<CatalogListCubit>(
              create: (_) => CatalogListCubit(
                watchServicesUsecase: WatchServicesUsecase(repo: repo),
                watchDepartmentsUsecase: WatchDepartmentsUsecase(repo: repo),
                watchNeedingPriceCountUsecase: WatchNeedingPriceCountUsecase(repo: repo),
              )..watch(),
              child: CatalogScreen(
                canManage: true,
                member: null,
                createChooseCubit: () => throw UnimplementedError(),
                createBulkCubit: () => throw UnimplementedError(),
                createDetailCubit: (String _) => throw UnimplementedError(),
                createManageCubit: () => ManageCatalogCubit(
                  saveServiceUsecase: SaveServiceUsecase(repo: repo),
                  saveDepartmentUsecase: SaveDepartmentUsecase(repo: repo),
                  setServiceActiveUsecase: SetServiceActiveUsecase(repo: repo),
                  setDepartmentActiveUsecase: SetDepartmentActiveUsecase(repo: repo),
                ),
              ),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router, settle: false);
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull);
    expect(find.text('Set up your services'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey<String>('setup_own')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey<String>('specialty_name')), findsOneWidget);
  });
}
