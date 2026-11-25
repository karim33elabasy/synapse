import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/theme/window_chrome.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('synapse/window');
  final List<Object?> calls = <Object?>[];

  setUp(() {
    calls.clear();
    WindowChrome.debugReset();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (MethodCall call) async {
        calls.add(<Object?>[call.method, call.arguments]);
        return null;
      },
    );
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
  });

  test('is a no-op where there is no runner channel (the test platform)', () async {
    await WindowChrome.setDark(true);
    expect(calls, isEmpty);
  });

  test('sends the theme on Windows and Linux, once per change', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    await WindowChrome.setDark(true);
    await WindowChrome.setDark(true);
    await WindowChrome.setDark(false);
    expect(calls, <Object?>[
      <Object?>['setDark', true],
      <Object?>['setDark', false],
    ]);
  });

  test('a runner without the handler is silently ignored', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.linux;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      null,
    );
    await expectLater(WindowChrome.setDark(true), completes);
  });
}
