import 'package:dartz/dartz.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/app.dart';
import 'package:synapse/core/auth/domain/entities/device_registration_entity.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_router.dart';
import 'package:synapse/core/settings/domain/display_size.dart';
import 'package:synapse/core/theme/app_zoom.dart';
import 'package:synapse/core/utils/services_locator.dart';

import '../../helpers/fake_patients.dart';
import '../../helpers/pump_app.dart';

/// The logical size the page is laid out at, read below the zoom.
Size _pageSize(WidgetTester tester) =>
    MediaQuery.sizeOf(tester.element(find.byKey(const ValueKey<String>('this_pc_display_size'))));

Future<void> _ctrl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pumpAndSettle();
}

/// A PC still loading its registration: the page shows the display size card all the same.
class _NoRegistration implements DeviceRepo {
  @override
  Stream<Either<Failure, DeviceRegistrationEntity?>> watchRegistration() =>
      Stream<Either<Failure, DeviceRegistrationEntity?>>.value(
        const Right<Failure, DeviceRegistrationEntity?>(null),
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

void main() {
  group('DisplaySize', () {
    test('steps up and down and stops at both ends', () {
      expect(DisplaySize.larger(100), 110);
      expect(DisplaySize.larger(125), 125);
      expect(DisplaySize.smaller(100), 90);
      expect(DisplaySize.smaller(80), 80);
      expect(DisplaySize.parse('110'), 110);
      expect(DisplaySize.parse('133'), isNull);
      expect(DisplaySize.parse(null), isNull);
    });

    test('Linux starts at 90% on a narrow screen, every other PC at 100%', () {
      expect(DisplaySize.platformDefault(platform: TargetPlatform.linux, logicalWidth: 960), 90);
      expect(DisplaySize.platformDefault(platform: TargetPlatform.linux, logicalWidth: 1920), 100);
      expect(DisplaySize.platformDefault(platform: TargetPlatform.windows, logicalWidth: 960), 100);
    });
  });

  group('Display size on This PC', () {
    setUp(() {
      registerFakeLocator();
      getIt.registerLazySingleton(() => WatchRegistrationUsecase(repo: _NoRegistration()));
    });
    tearDown(() => getIt.reset());

    testWidgets('lays the app out at the window size divided by the zoom, saved on this PC', (
      WidgetTester tester,
    ) async {
      final FakeDeviceSettingsRepo settings = FakeDeviceSettingsRepo()..displaySize = 125;
      await pumpApp(
        tester,
        router: AppRouter.create(initialLocation: '/settings/this-pc'),
        deviceSettings: settings,
      );
      expect(_pageSize(tester).width, closeTo(1366 / 1.25, 0.01));
      expect(_pageSize(tester).height, closeTo(768 / 1.25, 0.01));
      // Painted back up to fill the window: the card is drawn 1.25 times its laid-out width.
      final Finder card = find.byKey(const ValueKey<String>('this_pc_display_size'));
      final double laidOut = tester.getSize(card).width;
      final Rect painted = tester.getRect(card);
      expect(painted.width, closeTo(laidOut * 1.25, 0.01));

      // A tap lands on the scaled segment and is kept on this PC.
      await tester.tap(find.byKey(const ValueKey<String>('segment_80')));
      await tester.pumpAndSettle();
      expect(settings.displaySize, 80);
      expect(_pageSize(tester).width, closeTo(1366 / 0.8, 0.01));
    });

    testWidgets('Ctrl and +, - and 0 change the size from anywhere', (WidgetTester tester) async {
      final FakeDeviceSettingsRepo settings = FakeDeviceSettingsRepo();
      await pumpApp(
        tester,
        router: AppRouter.create(initialLocation: '/settings/this-pc'),
        deviceSettings: settings,
      );
      expect(_pageSize(tester).width, 1366, reason: '100% while nothing was chosen');

      await _ctrl(tester, LogicalKeyboardKey.equal);
      expect(settings.displaySize, 110);
      expect(_pageSize(tester).width, closeTo(1366 / 1.1, 0.01));

      await _ctrl(tester, LogicalKeyboardKey.minus);
      await _ctrl(tester, LogicalKeyboardKey.minus);
      expect(settings.displaySize, 90);
      expect(
        AppZoom.percentOf(
          tester.element(find.byKey(const ValueKey<String>('this_pc_display_size'))),
        ),
        90,
      );

      await _ctrl(tester, LogicalKeyboardKey.digit0);
      expect(settings.displaySize, isNull, reason: 'back to this PC default');
      expect(_pageSize(tester).width, 1366);

      // Without Ctrl the keys do nothing.
      await tester.sendKeyEvent(LogicalKeyboardKey.minus);
      await tester.pumpAndSettle();
      expect(settings.displaySize, isNull);
    });
  });

  group('Linux', () {
    tearDown(() => debugDefaultTargetPlatformOverride = null);

    Future<int> startPercent(WidgetTester tester, {required double screenLogicalWidth}) async {
      tester.view.display.devicePixelRatio = 2;
      tester.view.display.size = Size(screenLogicalWidth * 2, 1080);
      addTearDown(tester.view.display.reset);
      await tester.pumpWidget(
        AppZoomScope(
          chosen: null,
          onChanged: (_) {},
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Builder(
              builder: (BuildContext context) => Text('${AppZoom.percentOf(context)}'),
            ),
          ),
        ),
      );
      return AppZoom.percentOf(tester.element(find.byType(Text)));
    }

    testWidgets('a narrow screen (display scaling) starts at 90%', (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(await startPercent(tester, screenLogicalWidth: 960), 90);
      expect(maxSystemTextScale, 1.0, reason: 'GNOME "Large text" is not added on top');
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('a wide screen stays at 100%', (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      expect(await startPercent(tester, screenLogicalWidth: 1920), 100);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('Windows keeps 100% and text up to 130%', (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      expect(await startPercent(tester, screenLogicalWidth: 960), 100);
      expect(maxSystemTextScale, 1.3);
      debugDefaultTargetPlatformOverride = null;
    });
  });
}
