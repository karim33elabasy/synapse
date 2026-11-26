import 'package:bloc_test/bloc_test.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/features/guide/domain/help_state.dart';
import 'package:synapse/features/guide/presentation/manager/help_cubit.dart';
import 'package:synapse/features/guide/presentation/widgets/help_scope.dart';

class _MockHelpCubit extends MockCubit<HelpState> implements HelpCubit {}

class _Counter extends StatefulWidget {
  const _Counter();

  static int mounts = 0;

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  @override
  void initState() {
    super.initState();
    _Counter.mounts++;
  }

  @override
  Widget build(BuildContext context) => const SizedBox();
}

void main() {
  testWidgets('the shell under it is never mounted again when members sign in or switch', (
    WidgetTester tester,
  ) async {
    _Counter.mounts = 0;
    const Widget shell = _Counter();
    HelpCubit create() {
      final _MockHelpCubit cubit = _MockHelpCubit();
      whenListen(cubit, const Stream<HelpState>.empty(), initialState: const HelpState());
      return cubit;
    }

    Future<void> pumpFor(String memberId) =>
        tester.pumpWidget(HelpScope(memberId: memberId, create: create, child: shell));

    await pumpFor('');
    await pumpFor('m1'); // the first sign-in wraps the provider around the shell
    await pumpFor('m2'); // switch user: a fresh cubit
    await pumpFor(''); // locked: the last cubit is kept
    expect(_Counter.mounts, 1);
  });
}
