import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/auth/manager/activity_monitor.dart';
import 'package:synapse/core/auth/manager/draft_registry.dart';
import 'package:synapse/core/auth/manager/idle_lock_cubit.dart';
import 'package:synapse/core/auth/manager/registration_gate.dart';
import 'package:synapse/core/auth/manager/session_bloc.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/widgets/app_activity_detector.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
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
  const LockLayer({
    required this.child,
    this.navigatorContext,
    this.backButtonDispatcher,
    this.onPersonPicked,
    this.registration,
    super.key,
  });

  final Widget child;

  /// Whether this PC belongs to a clinic. While it is known not to (a new PC), the welcome
  /// screens underneath do the first sign-in and the PC setup, so the lock screen stays away:
  /// otherwise a new PC asked for the password on the lock screen, then a PIN, and then again
  /// on the welcome screen. After the setup the person who signed in only chooses their PIN.
  /// Null (tests) always locks.
  final RegistrationGate? registration;

  /// A person was picked on the lock screen (before their PIN): the app shows their language
  /// and their male or female forms at once.
  final void Function(String memberId)? onPersonPicked;

  /// The router's back button dispatcher. While locked, the system Back (Android) steps back on
  /// the lock screen and never reaches the hidden app underneath.
  final BackButtonDispatcher? backButtonDispatcher;

  /// A context inside the app's navigator (for dialogs and navigation), from the router.
  final BuildContext? Function()? navigatorContext;

  @override
  State<LockLayer> createState() => _LockLayerState();
}

class _LockLayerState extends State<LockLayer> {
  late final ActivityMonitor _monitor;
  final DraftRegistry _drafts = DraftRegistry();
  LockCubit? _lock;
  ChildBackButtonDispatcher? _back;

  @override
  void initState() {
    super.initState();
    final BackButtonDispatcher? root = widget.backButtonDispatcher;
    if (root != null) {
      _back = ChildBackButtonDispatcher(root)..addCallback(_onSystemBack);
    }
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
    _lock ??= context.read<LockCubitFactory>().create((member) {
      context.read<SessionBloc>().add(Unlocked(member));
      if (_lock?.takeShortPinNotice() ?? false) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) {
            return;
          }
          try {
            AppToast.show(
              context,
              message: AuthStrings.pinUpgradePrompt.tr(),
              tone: AppTone.warning,
              duration: const Duration(seconds: 10),
            );
          } on Object {
            // No overlay above this layer (a bare test host): nothing to show.
          }
        });
      }
    });
    final SessionState s = context.read<SessionBloc>().state;
    _previous ??= s;
    if (s is SessionUnlocked) {
      _monitor.start();
    } else {
      _takeBack();
    }
  }

  /// Puts the lock screen first in line for the system Back. Waits for the frame: the router
  /// (built below this layer) must have registered with the root dispatcher first.
  void _takeBack() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final BackButtonDispatcher? root = widget.backButtonDispatcher;
      if (mounted && _back != null && root != null && root.hasCallbacks) {
        _back!.takePriority();
      }
    });
  }

  /// System Back while locked: one step back on the lock screen, and always handled here so the
  /// hidden screen underneath is never popped (and the app is not closed by accident).
  Future<bool> _onSystemBack() async {
    if (!mounted) {
      return false;
    }
    final SessionState s = context.read<SessionBloc>().state;
    if (s is SessionUnlocked || _newPc) {
      return false;
    }
    _lock?.back(s is SessionLocked ? s.members : const []);
    return true;
  }

  @override
  void dispose() {
    final ChildBackButtonDispatcher? back = _back;
    if (back != null) {
      back.removeCallback(_onSystemBack);
      widget.backButtonDispatcher?.forget(back);
    }
    _monitor.dispose();
    _lock?.close();
    super.dispose();
  }

  void _onSession(SessionState previous, SessionState state) {
    if (state is SessionUnlocked) {
      _monitor.start();
    } else {
      _monitor.stop();
      // Another back listener may have taken priority while the app was in use.
      _takeBack();
      if (state is SessionLocked) {
        if (previous is SessionLocked) {
          // Already on the lock screen: the member list only changed (a wrong PIN counts an
          // attempt). Do not throw the person back to the list or clear the error.
          _lock?.peopleChanged(state.members);
        } else {
          _lock?.showPeople(state.members, preselect: state.lastMemberId);
        }
      } else if (state is SessionNoMember) {
        _lock?.showPeople(const []);
      }
    }
  }

  SessionState? _previous;

  /// A PC known not to belong to a clinic yet: the welcome screens are showing.
  bool get _newPc {
    final RegistrationGate? gate = widget.registration;
    return gate != null && gate.isKnown && !gate.isRegistered;
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: <BlocListener<dynamic, dynamic>>[
        BlocListener<SessionBloc, SessionState>(
          listener: (BuildContext context, SessionState state) {
            final SessionState previous = _previous ?? const SessionStarting();
            _previous = state;
            _onSession(previous, state);
          },
        ),
        // A person picked on the lock screen: the PIN screen already speaks their language and
        // uses their male or female forms.
        BlocListener<LockCubit, LockScreenState>(
          bloc: _lock,
          listenWhen: (LockScreenState a, LockScreenState b) =>
              b.memberId != null && a.memberId != b.memberId,
          listener: (BuildContext context, LockScreenState state) =>
              widget.onPersonPicked?.call(state.memberId!),
        ),
        BlocListener<IdleLockCubit, StreamState<int>>(
          listener: (BuildContext context, StreamState<int> state) {
            if (state is SuccessStreamState<int>) {
              _monitor.setMinutes(state.data);
            }
          },
        ),
      ],
      child: ListenableBuilder(
        listenable: widget.registration ?? _noGate,
        builder: (BuildContext context, Widget? _) => _layer(context),
      ),
    );
  }

  static final Listenable _noGate = ValueNotifier<int>(0);

  Widget _layer(BuildContext context) {
    return BlocBuilder<SessionBloc, SessionState>(
      builder: (BuildContext context, SessionState state) {
        final bool unlocked = state is SessionUnlocked;
        final bool locked = !unlocked && !_newPc;
        return DraftScope(
          registry: _drafts,
          child: CallbackShortcuts(
            // Lock and switch user work from anywhere, also with a sheet open.
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.keyL, control: true): () {
                if (unlocked) {
                  context.read<SessionBloc>().add(const LockRequested());
                }
              },
              const SingleActivator(LogicalKeyboardKey.keyL, control: true, shift: true): () {
                final BuildContext? nav = widget.navigatorContext?.call();
                if (unlocked && nav != null) {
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
                        // lock screen brings its own navigator, and with it an overlay, for
                        // menus (the language picker), tooltips and text selection.
                        child: Navigator(
                          onGenerateRoute: (RouteSettings settings) => PageRouteBuilder<void>(
                            settings: settings,
                            transitionDuration: Duration.zero,
                            reverseTransitionDuration: Duration.zero,
                            pageBuilder: (_, _, _) => const LockOverlay(),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
