import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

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
/// show **Details** (two panes) or **Back** (one pane). The person overlay has its own close
/// button (X, "Close") at the top end, and Esc closes it too.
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

  /// The person overlay's close button (X).
  static const Key closePersonKey = ValueKey<String>('three_pane_close_person');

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
                  child: _Pane(solid: true, child: list),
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
                        child: _Pane(solid: true, child: list),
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
                  : _Pane(solid: !showThread, child: showThread ? thread(context, layout) : list),
          },
        );
      },
    );
  }
}

/// One pane: a glass card on the canvas that clips its content. The conversation list is
/// [solid] (a list never sits on glass, FR-014).
class _Pane extends StatelessWidget {
  const _Pane({required this.child, this.raised = false, this.solid = false});

  final Widget child;
  final bool raised;
  final bool solid;

  @override
  Widget build(BuildContext context) {
    return AppGlass(
      kind: GlassKind.pane,
      radius: BorderRadius.circular(AppSizes.rLg),
      solid: solid,
      shadowLevel: raised ? 2 : 1,
      child: ClipRRect(borderRadius: BorderRadius.circular(AppSizes.rLg), child: child),
    );
  }
}

/// The person pane over the thread. It carries a close button (X) at the top end, 44 px with
/// its focus margin, and Esc closes it while the keyboard is in it (it takes the keyboard when it
/// opens).
class _Overlay extends StatelessWidget {
  const _Overlay({required this.child, this.onClose, this.raised = true});

  final Widget child;
  final VoidCallback? onClose;
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final VoidCallback? close = onClose;
    if (close == null) {
      return _Pane(raised: raised, child: child);
    }
    final Widget pane = _Pane(
      raised: raised,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.only(
              top: AppSizes.s8,
              end: AppSizes.s8,
              start: AppSizes.s8,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: AppIconButton(
                key: AppThreePane.closePersonKey,
                icon: AppIcons.close,
                tooltip: CommonStrings.close.tr(),
                onPressed: close,
              ),
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): close,
      },
      child: FocusScope(autofocus: true, child: pane),
    );
  }
}
