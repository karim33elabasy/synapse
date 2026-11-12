import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/role_key.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/presentation/manager/price_entry_cubit.dart';
import 'package:synapse/features/catalog/presentation/price_entry_screen.dart';

import '../../../helpers/fake_catalog.dart';
import '../../../helpers/pump_app.dart';

/// Enter prices from the keyboard (specs/003 T076).
void main() {
  Future<FakeCatalogRepo> pump(WidgetTester tester) async {
    final FakeCatalogRepo repo = FakeCatalogRepo(
      services: <ServiceEntity>[
        ServiceEntity.fake(id: 'a', name: 'Scaling'),
        ServiceEntity.fake(id: 'b', name: 'Xray'),
      ],
    );
    final GoRouter router = GoRouter(
      routes: <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => Material(
            child: BlocProvider<PriceEntryCubit>(
              create: (_) => PriceEntryCubit(
                watchServicesUsecase: WatchServicesUsecase(repo: repo),
                watchCurrencyUsecase: WatchClinicCurrencyUsecase(repo: repo),
                setClinicPriceUsecase: SetClinicPriceUsecase(repo: repo),
                member: const CurrentMember(
                  memberId: 'owner',
                  displayName: 'Sara',
                  roleKey: RoleKey.owner,
                  permissions: <Permission>{Permission.catalogManage},
                ),
              )..watch(),
              child: const PriceEntryScreen(),
            ),
          ),
        ),
      ],
    );
    await pumpApp(tester, router: router);
    await tester.pump(const Duration(milliseconds: 200));
    return repo;
  }

  bool focused(WidgetTester tester, String id) {
    final EditableText field = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(ValueKey<String>('price_row_$id')),
        matching: find.byType(EditableText),
      ),
    );
    return field.focusNode.hasFocus;
  }

  testWidgets('typing 250 and Enter saves 25000 and moves to the next row', (
    WidgetTester tester,
  ) async {
    final FakeCatalogRepo repo = await pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('price_row_a')),
        matching: find.byType(EditableText),
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('price_row_a')),
        matching: find.byType(EditableText),
      ),
      '250',
    );
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump(const Duration(milliseconds: 200));

    expect(repo.priceWrites, hasLength(1));
    expect(repo.priceWrites.single.itemId, 'a');
    expect(repo.priceWrites.single.price!.minor, 25000);
    expect(focused(tester, 'b'), isTrue, reason: 'focus moves to the next row');
  });

  testWidgets('typing abc and Enter shows the error and keeps the focus', (
    WidgetTester tester,
  ) async {
    final FakeCatalogRepo repo = await pump(tester);
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey<String>('price_row_a')),
        matching: find.byType(EditableText),
      ),
    );
    await tester.pump();
    await tester.enterText(
      find.descendant(
        of: find.byKey(const ValueKey<String>('price_row_a')),
        matching: find.byType(EditableText),
      ),
      'abc',
    );
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump(const Duration(milliseconds: 200));

    expect(repo.priceWrites, isEmpty);
    expect(find.text('Enter the price as a number, for example 250.'), findsOneWidget);
    expect(focused(tester, 'a'), isTrue, reason: 'the focus stays on the row with the error');
  });
}
