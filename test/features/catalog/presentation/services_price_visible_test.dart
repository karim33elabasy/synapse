import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/presentation/catalog_screen.dart';
import 'package:synapse/features/catalog/presentation/manager/catalog_list_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/manage_catalog_cubit.dart';
import 'package:synapse/features/catalog/presentation/manager/price_entry_cubit.dart';

import '../../../helpers/fake_catalog.dart';
import '../../../helpers/pump_app.dart';

/// F72: the Services list shows each price in English as in Arabic with the bulk sheet closed
/// (the price column is language independent: an editable field for a manager, text otherwise).
void main() {
  for (final Locale locale in <Locale>[const Locale('en'), const Locale('ar', 'EG')]) {
    for (final bool manager in <bool>[true, false]) {
      testWidgets('prices show (${locale.toLanguageTag()}, manager: $manager)', (
        WidgetTester tester,
      ) async {
        final FakeCatalogRepo repo = FakeCatalogRepo(
          services: <ServiceEntity>[
            ServiceEntity.fake(
              id: 'a',
              name: 'Scaling',
              price: Money(300000, CurrencyCode.of('EGP')),
            ),
          ],
        );
        const CurrentMember owner = CurrentMember(
          memberId: 'owner',
          displayName: 'Sara',
          roleKey: RoleKey.owner,
          permissions: <Permission>{Permission.catalogManage},
        );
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
                    canManage: manager,
                    member: owner,
                    createChooseCubit: () => throw UnimplementedError(),
                    createBulkCubit: () => throw UnimplementedError(),
                    createDetailCubit: (String _) => throw UnimplementedError(),
                    createPriceCubit: manager
                        ? () => PriceEntryCubit(
                            watchServicesUsecase: WatchServicesUsecase(repo: repo),
                            watchCurrencyUsecase: WatchClinicCurrencyUsecase(repo: repo),
                            setClinicPriceUsecase: SetClinicPriceUsecase(repo: repo),
                            member: owner,
                          )
                        : null,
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
        await pumpApp(tester, router: router, locale: locale, settle: false);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(tester.takeException(), isNull);
        expect(find.text('Scaling'), findsOneWidget);
        // The price is on screen: in the field (manager) or as text.
        final bool inField = find
            .byWidgetPredicate(
              (Widget w) => w is EditableText && w.controller.text.contains('3000'),
            )
            .evaluate()
            .isNotEmpty;
        final bool asText = find.textContaining('3,000').evaluate().isNotEmpty;
        expect(inField || asText, isTrue, reason: 'the price of Scaling must be visible');
      });
    }
  }
}
