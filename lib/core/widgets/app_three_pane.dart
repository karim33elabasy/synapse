import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';

/// How [AppThreePane] is laid out at the current width (specs/016 ui-contract "/inbox").
enum AppPaneLayout {
  /// 1600 and up: list · thread · person side by side.
  three,

  /// 900 to 1599 (the 1366 reception PC included): list · thread; the person pane opens as an
  /// overlay from the caller's **Details** button.
  two,

  /// Under 900: one pane at a time (list → thread, with Back).
  one,
}

/// The Inbox layout: list 340 · thread flexible · person 340, each pane a card on the canvas,
/// 16 apart. It folds by width ([AppPaneLayout]); the thread is built with the layout so it can
/// show **Details** (two panes) or **Back** (one pane). Esc closes the person overlay.
class AppThreePane extends StatelessWidget {
  const AppThreePane({
    required this.list,
    required this.thread,
    this.person,
    this.showThread = false,
    this.personOpen = false,
    this.onClosePerson,
    super.key,
  });

  final Widget list;

  /// The thread, told which layout it is in.
  final Widget Function(BuildContext context, AppPaneLayout layout) thread;

  /// The person pane; null when no conversation is open.
  final Widget? person;

  /// One-pane layout only: show the thread instead of the list.
  final bool showThread;

  /// Two- and one-pane layouts: the person pane is open over the thread.
  final bool personOpen;
  final VoidCallback? onClosePerson;

  static AppPaneLayout layoutFor(double width) {
    if (width >= AppSizes.bpInboxThreePanes) {
      return AppPaneLayout.three;
    }
    if (width >= AppSizes.bpDesktop) {
      return AppPaneLayout.two;
    }
    return AppPaneLayout.one;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final AppPaneLayout layout = layoutFor(box.maxWidth);
        final Widget? p = person;
        return Padding(
          padding: const EdgeInsets.all(AppSizes.s16),
          child: switch (layout) {
            AppPaneLayout.three => Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s16,
              children: <Widget>[
                SizedBox(
                  width: AppSizes.inboxPane,
                  child: _Pane(child: list),
                ),
                Expanded(child: _Pane(child: thread(context, layout))),
                if (p != null)
                  SizedBox(
                    width: AppSizes.inboxPane,
                    child: _Pane(child: p),
                  ),
              ],
            ),
            AppPaneLayout.two => Stack(
              children: <Widget>[
                Positioned.fill(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSizes.s16,
                    children: <Widget>[
                      SizedBox(
                        width: AppSizes.inboxPane,
                        child: _Pane(child: list),
                      ),
                      Expanded(child: _Pane(child: thread(context, layout))),
                    ],
                  ),
                ),
                if (p != null && personOpen)
                  PositionedDirectional(
                    top: 0,
                    bottom: 0,
                    end: 0,
                    width: AppSizes.inboxPane,
                    child: _Overlay(onClose: onClosePerson, child: p),
                  ),
              ],
            ),
            AppPaneLayout.one =>
              (p != null && personOpen)
                  ? _Overlay(onClose: onClosePerson, raised: false, child: p)
                  : _Pane(child: showThread ? thread(context, layout) : list),
          },
        );
      },
    );
  }
}

/// One pane: a card on the canvas that clips its content.
class _Pane extends StatelessWidget {
  const _Pane({required this.child, this.raised = false});

  final Widget child;
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r12),
        border: Border.all(color: c.border),
        boxShadow: raised
            ? AppShadows.level2(c)
            : <BoxShadow>[
                BoxShadow(
                  color: c.shadow.withValues(alpha: 0.06),
                  blurRadius: AppSizes.s12,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: child,
    );
  }
}

/// The person pane over the thread; Esc closes it.
class _Overlay extends StatelessWidget {
  const _Overlay({required this.child, this.onClose, this.raised = true});

  final Widget child;
  final VoidCallback? onClose;
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? close = onClose;
    final Widget pane = _Pane(raised: raised, child: child);
    if (close == null) {
      return pane;
    }
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): close,
      },
      child: FocusScope(child: pane),
    );
  }
}
