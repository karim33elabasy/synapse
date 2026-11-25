import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/widgets/app_ambient_canvas.dart';

import '../../helpers/pump_app.dart';

/// Counts its mounts, so a test sees whether the canvas rebuilt its child into a new place.
class _Probe extends StatefulWidget {
  const _Probe({required this.mounts});

  final List<int> mounts;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  void initState() {
    super.initState();
    widget.mounts.add(1);
  }

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}

void main() {
  testWidgets('a change of effects level keeps the child where it is (no remount)', (
    WidgetTester tester,
  ) async {
    final List<int> mounts = <int>[];
    final Widget canvas = AppAmbientCanvas(child: _Probe(mounts: mounts));
    await pumpComponent(tester, canvas);
    await pumpComponent(tester, canvas, effects: EffectsLevel.off);
    await pumpComponent(tester, canvas, effects: EffectsLevel.light);
    expect(mounts, hasLength(1));
  });

  // The macOS debug crash: the Automatic effects governor stepped down to Off, the shell's
  // canvas changed shape and the same shell child (holding a single-subscription stream, as the
  // router's update gate did) was mounted again and listened to that stream twice.
  testWidgets('a single-subscription StreamBuilder under the canvas survives a level change', (
    WidgetTester tester,
  ) async {
    final StreamController<int> source = StreamController<int>();
    addTearDown(source.close);
    final Widget canvas = AppAmbientCanvas(
      child: StreamBuilder<int>(
        stream: source.stream,
        builder: (BuildContext context, AsyncSnapshot<int> snap) => Text('${snap.data}'),
      ),
    );
    await pumpComponent(tester, canvas);
    await pumpComponent(tester, canvas, effects: EffectsLevel.off);
    expect(tester.takeException(), isNull);
    source.add(7);
    await tester.pump();
    await tester.pump();
    expect(find.text('7'), findsOneWidget);
  });
}
