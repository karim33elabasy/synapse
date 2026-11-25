import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/widgets/app_watch_builder.dart';

/// Opens a fresh single-subscription stream per call, as a PowerSync/drift watch does.
class _Source {
  final List<StreamController<String>> opened = <StreamController<String>>[];
  final List<String> keys = <String>[];

  Stream<String> watch(String key) {
    keys.add(key);
    final StreamController<String> c = StreamController<String>();
    opened.add(c);
    return c.stream;
  }

  StreamController<String> get last => opened.last;
}

/// Puts [child] either straight under the root or under a Padding, so the test can change the
/// shape above it and force it to be mounted again (as the shell canvas did on a level change).
Widget _host(Widget child, {required bool wrapped}) => Directionality(
  textDirection: TextDirection.ltr,
  child: wrapped ? Padding(padding: const EdgeInsets.all(1), child: child) : child,
);

Widget _text(BuildContext context, AsyncSnapshot<String> snap) =>
    Text(snap.hasError ? 'error ${snap.error}' : '${snap.connectionState.name} ${snap.data}');

void main() {
  testWidgets('a reused widget mounted again opens a stream of its own (no double listen)', (
    WidgetTester tester,
  ) async {
    final _Source source = _Source();
    final Widget watcher = AppWatchBuilder<String>(
      watch: () => source.watch('a'),
      watchKey: 'a',
      builder: _text,
    );
    await tester.pumpWidget(_host(watcher, wrapped: false));
    await tester.pumpWidget(_host(watcher, wrapped: true));
    expect(tester.takeException(), isNull);
    expect(source.opened, hasLength(2));
    expect(source.opened.first.hasListener, isFalse, reason: 'the first mount was cancelled');

    source.last.add('x');
    await tester.pump();
    await tester.pump();
    expect(find.text('active x'), findsOneWidget);
  });

  testWidgets('initial data shows before the first event; a new closure alone keeps the stream', (
    WidgetTester tester,
  ) async {
    final _Source source = _Source();
    Widget build() => _host(
      AppWatchBuilder<String>(
        watch: () => source.watch('a'),
        watchKey: 'a',
        initialData: 'start',
        builder: _text,
      ),
      wrapped: false,
    );
    await tester.pumpWidget(build());
    expect(find.text('waiting start'), findsOneWidget);
    await tester.pumpWidget(build());
    await tester.pumpWidget(build());
    expect(source.opened, hasLength(1));
  });

  testWidgets('a new watchKey cancels the old stream and listens to a new one', (
    WidgetTester tester,
  ) async {
    final _Source source = _Source();
    Widget build(String key) => _host(
      AppWatchBuilder<String>(watch: () => source.watch(key), watchKey: key, builder: _text),
      wrapped: false,
    );
    await tester.pumpWidget(build('a'));
    source.last.add('one');
    await tester.pump();
    await tester.pump();
    expect(find.text('active one'), findsOneWidget);

    await tester.pumpWidget(build('b'));
    expect(source.keys, <String>['a', 'b']);
    expect(source.opened.first.hasListener, isFalse);
    expect(find.text('waiting one'), findsOneWidget, reason: 'the last data stays meanwhile');

    source.last.addError('boom');
    await tester.pump();
    await tester.pump();
    expect(find.text('error boom'), findsOneWidget);
  });

  testWidgets('removing the widget cancels its subscription', (WidgetTester tester) async {
    final _Source source = _Source();
    await tester.pumpWidget(
      _host(
        AppWatchBuilder<String>(watch: () => source.watch('a'), builder: _text),
        wrapped: false,
      ),
    );
    expect(source.last.hasListener, isTrue);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(source.last.hasListener, isFalse);
  });
}
