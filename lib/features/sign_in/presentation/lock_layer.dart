import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/manager/activity_monitor.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/auth/manager/idle_lock_cubit.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_activity_detector.dart';
import 'package:synapse/core/widgets/draft_scope.dart';
import 'package:synapse/features/sign_in/presentation/lock_overlay.dart';
import 'package:synapse/features/sign_in/presentation/manager/lock_cubit.dart';
import 'package:synapse/features/sign_in/presentation/switch_user.dart';

/// Puts the lock screen above the whole app and runs the idle lock.
///
/// While nobody is working the app underneath stays alive (so the open screen and typed text
/// are still there after unlocking) but cannot be reached by mouse or screen reader, and the
/// opaque lock screen hides it (privacy: hidden, not blurred). The lock screen is its own focus
/// scope, so the keyboard stays inside it and the app's shortcuts do not fire behind it.
class LockLayer extends StatefulWidget {
  const LockLayer({required this.child, this.navigatorContext, super.key});

  final Widget child;

  /// A context inside the app's navigator (for dialogs and navigation), from the router.
  final BuildContext? Function()? navigatorContext;

  @override
  State<LockLayer> createState() => _LockLayerState();
}

class _LockLayerState extends State<LockLayer> {
  late final ActivityMonitor _monitor;
  final DraftRegistry _drafts = DraftRegistry();
  LockCubit? _lock;

  @override
  void initState() {
    super.initState();
    _monitor = ActivityMonitor(
      onIdle: () {
        if (mounted) {
          context.read<SessionBloc>().add(const IdleElapsed());
        }
      },
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lock ??= context.read<LockCubitFactory>().create(
      (member) => context.read<SessionBloc>().add(Unlocked(member)),
    );
    final SessionState s = context.read<SessionBloc>().state;
    if (s is SessionUnlocked) {
      _monitor.start();
    }
  }

  @override
  void dispose() {
    _monitor.dispose();
    _lock?.close();
    super.dispose();
  }

  void _onSession(SessionState state) {
    if (state is SessionUnlocked) {
      _monitor.start();
    } else {
      _monitor.stop();
      if (state is SessionLocked) {
        _lock?.showPeople(state.members, preselect: state.lastMemberId);
      } else if (state is SessionNoMember) {
        _lock?.showPeople(const []);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        BlocListener<SessionBloc, SessionState>(
          listener: (BuildContext context, SessionState state) => _onSession(state),
        ),
        BlocListener<IdleLockCubit, StreamState<int>>(
          listener: (BuildContext context, StreamState<int> state) {
            if (state is SuccessStreamState<int>) {
              _monitor.setMinutes(state.data);
            }
          },
        ),
      ],
      child: BlocBuilder<SessionBloc, SessionState>(
        builder: (BuildContext context, SessionState state) {
          final bool locked = state is! SessionUnlocked;
          return DraftScope(
            registry: _drafts,
            child: CallbackShortcuts(
              // Lock and switch user work from anywhere, also with a sheet open.
              bindings: <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.keyL, control: true): () {
                  if (!locked) {
                    context.read<SessionBloc>().add(const LockRequested());
                  }
                },
                const SingleActivator(LogicalKeyboardKey.keyL, control: true, shift: true): () {
                  final BuildContext? nav = widget.navigatorContext?.call();
                  if (!locked && nav != null) {
                    switchUser(nav);
                  }
                },
              },
              child: AppActivityDetector(
                onActivity: _monitor.poke,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    ExcludeSemantics(excluding: locked, child: widget.child),
                    if (locked)
                      Positioned.fill(
                        child: BlocProvider<LockCubit>.value(
                          value: _lock!,
                          // The app's navigator (and its overlay) is below this layer, so the
                          // lock screen brings its own overlay for tooltips and text selection.
                          child: Overlay(
                            initialEntries: <OverlayEntry>[
                              OverlayEntry(builder: (BuildContext _) => const LockOverlay()),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
