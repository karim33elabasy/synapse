import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/features/guide/domain/help_state.dart';
import 'package:synapse/features/guide/presentation/manager/help_cubit.dart';
import 'package:synapse/features/guide/presentation/widgets/help_switch.dart';

/// Gives the signed-in member's [HelpCubit] to every screen of the shell and shows the one-time
/// "Help is now off" note when it is due. Another member signing in (switch user) gets a fresh
/// cubit; while the PC is locked ([memberId] empty) the last one is kept. The screens under it
/// keep their state either way: [child] sits under a [GlobalKey] owned by this state, so when
/// the first member signs in and the provider is wrapped around it, the child is moved, never
/// mounted again (a remount would reset the shell and re-listen its streams).
class HelpScope extends StatefulWidget {
  const HelpScope({required this.memberId, required this.create, required this.child, super.key});

  /// The member working now, or empty while nobody is signed in.
  final String memberId;
  final HelpCubit Function() create;
  final Widget child;

  @override
  State<HelpScope> createState() => _HelpScopeState();
}

class _HelpScopeState extends State<HelpScope> {
  HelpCubit? _cubit;
  String _for = '';
  final GlobalKey _childKey = GlobalKey(debugLabel: 'help_scope_child');

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(HelpScope old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.memberId.isEmpty || widget.memberId == _for) {
      return;
    }
    _cubit?.close();
    _for = widget.memberId;
    _cubit = widget.create();
  }

  @override
  void dispose() {
    _cubit?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final HelpCubit? cubit = _cubit;
    final Widget child = KeyedSubtree(key: _childKey, child: widget.child);
    if (cubit == null) {
      return child;
    }
    return BlocProvider<HelpCubit>.value(
      value: cubit,
      child: BlocListener<HelpCubit, HelpState>(
        listenWhen: (HelpState a, HelpState b) => !a.showOffNote && b.showOffNote,
        listener: (BuildContext ctx, HelpState s) => showHelpOffNote(ctx, cubit),
        child: child,
      ),
    );
  }
}
