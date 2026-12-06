import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/app_gate/presentation/app_gate_cubit.dart';
import 'package:synapse/core/app_gate/presentation/widgets/gate_lock_screen.dart';
import 'package:synapse/core/strings/app_gate_strings.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Sits above everything in a window of the app (the router, its dialogs, the PIN lock): every copy of the app on
/// this PC reads the same gate notes, so each window locks and unlocks with the others.
///
/// * Locked: the app below stays mounted (nothing typed is lost, nothing is closed) but is hidden, out of focus and
///   cannot be clicked or reached by a shortcut; the lock screen covers the window and cannot be dismissed.
/// * 3 days or less before the offline lock: the red panel at the top of the window, never dismissed.
class AppGateLayer extends StatelessWidget {
  const AppGateLayer({required this.child, this.onOpen, super.key});

  final Widget child;

  /// Opens a support link from the lock screen.
  final Future<void> Function(Uri uri)? onOpen;

  @override
  Widget build(BuildContext context) {
    AppGateCubit? cubit;
    try {
      cubit = context.read<AppGateCubit>();
    } on Object {
      cubit = null;
    }
    if (cubit == null) {
      return child;
    }
    return BlocBuilder<AppGateCubit, GateView>(
      bloc: cubit,
      builder: (BuildContext context, GateView v) {
        final bool locked = v.ready && v.gate.locked;
        final bool red = v.ready && v.gate.showRedPanel;
        return Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Column(
              children: <Widget>[
                if (red)
                  Material(
                    type: MaterialType.transparency,
                    child: GateRedPanel(view: v),
                  )
                else
                  const SizedBox.shrink(),
                Expanded(
                  child: Offstage(
                    offstage: locked,
                    child: TickerMode(
                      enabled: !locked,
                      child: ExcludeFocus(
                        excluding: locked,
                        child: ExcludeSemantics(excluding: locked, child: child),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            if (locked)
              Positioned.fill(
                // The app's navigator is hidden below: the lock screen brings its own, and with it an overlay for
                // tooltips and focus.
                child: Navigator(
                  onGenerateRoute: (RouteSettings settings) => PageRouteBuilder<void>(
                    settings: settings,
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                    pageBuilder: (BuildContext context, _, _) => Material(
                      type: MaterialType.transparency,
                      child: BlocBuilder<AppGateCubit, GateView>(
                        bloc: cubit,
                        builder: (BuildContext context, GateView v) =>
                            GateLockScreen(view: v, onOpen: onOpen),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// The red panel of the last 3 days: the exact date and time of the lock and "Try to connect".
class GateRedPanel extends StatelessWidget {
  const GateRedPanel({required this.view, super.key});

  final GateView view;

  @override
  Widget build(BuildContext context) {
    final DateTime? at = view.gate.lockAt;
    return AppAlertStrip(
      key: const ValueKey<String>('gate_red_panel'),
      tone: AppAlertTone.danger,
      icon: AppIcons.syncOffline,
      message: AppGateStrings.noticeRed.tr(
        args: <String>[at == null ? '' : AppFormat.dateTime(at, context.locale.languageCode)],
      ),
      actionLabel: (view.checking ? AppGateStrings.checking : AppGateStrings.tryConnect).tr(),
      onAction: view.checking ? null : context.read<AppGateCubit>().tryConnect,
    );
  }
}
