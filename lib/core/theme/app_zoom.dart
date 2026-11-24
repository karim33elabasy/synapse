import 'dart:ui' show Display;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/settings/domain/display_size.dart';

/// The display size in use below it, in percent (Settings › This PC › Display size).
class AppZoom extends InheritedWidget {
  const AppZoom({required this.percent, required this.chosen, required super.child, super.key});

  /// The size the interface is drawn at now.
  final int percent;

  /// False while nobody chose a size on this PC ([percent] is this PC's default).
  final bool chosen;

  static AppZoom? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppZoom>();

  /// The size in use, 100 outside an [AppZoomScope].
  static int percentOf(BuildContext context) => maybeOf(context)?.percent ?? DisplaySize.normal;

  @override
  bool updateShouldNotify(AppZoom oldWidget) =>
      oldWidget.percent != percent || oldWidget.chosen != chosen;
}

/// Draws the whole interface larger or smaller, like a browser's zoom.
///
/// The child is laid out at the window size divided by the zoom, and painted scaled back up to
/// fill the window, so every screen, dialog, side sheet, menu and tooltip (they all live in the
/// Navigator's overlay below this widget) grows or shrinks together and hit-testing follows the
/// transform. `MediaQuery` below reports the smaller (or larger) logical size, with the device
/// pixel ratio raised by the same factor so pictures stay sharp.
///
/// Ctrl and + (or =) makes it bigger, Ctrl and - smaller, Ctrl and 0 goes back to this PC's
/// default, from anywhere in the app (also when nothing has the keyboard focus).
class AppZoomScope extends StatefulWidget {
  const AppZoomScope({
    required this.chosen,
    required this.onChanged,
    required this.child,
    super.key,
  });

  /// The size chosen on this PC; null uses this PC's default (see DisplaySize.platformDefault).
  final int? chosen;

  /// Called by the keyboard shortcuts with the new size; null for "back to the default".
  final ValueChanged<int?> onChanged;

  final Widget child;

  @override
  State<AppZoomScope> createState() => _AppZoomScopeState();
}

class _AppZoomScopeState extends State<AppZoomScope> {
  /// This PC's default size, decided once from the first known screen width so that resizing
  /// the window never changes it.
  int? _default;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    super.dispose();
  }

  int get _percent => widget.chosen ?? _default ?? DisplaySize.normal;

  bool _onKey(KeyEvent event) {
    if (event is KeyUpEvent) {
      return false;
    }
    final HardwareKeyboard keyboard = HardwareKeyboard.instance;
    if (!keyboard.isControlPressed || keyboard.isAltPressed || keyboard.isMetaPressed) {
      return false;
    }
    switch (_ZoomKey.of(event)) {
      case _ZoomKey.larger:
        widget.onChanged(DisplaySize.larger(_percent));
        return true;
      case _ZoomKey.smaller:
        widget.onChanged(DisplaySize.smaller(_percent));
        return true;
      case _ZoomKey.reset:
        widget.onChanged(null);
        return true;
      case null:
        return false;
    }
  }

  /// The logical width that decides the default: the screen's when the system reports it (it
  /// reflects the display scaling), otherwise the window's.
  double _startWidth(BuildContext context) {
    final double window = MediaQuery.sizeOf(context).width;
    try {
      final Display display = View.of(context).display;
      if (display.size.width > 0 && display.devicePixelRatio > 0) {
        return display.size.width / display.devicePixelRatio;
      }
    } on Object {
      // No screen information on this platform: the window decides.
    }
    return window;
  }

  @override
  Widget build(BuildContext context) {
    if (_default == null) {
      final double width = _startWidth(context);
      // Before the first real metrics the window can be empty: decide on the next build.
      if (width > 0) {
        _default = DisplaySize.platformDefault(
          platform: defaultTargetPlatform,
          logicalWidth: width,
        );
      }
    }
    final int percent = _percent;
    return AppZoom(
      percent: percent,
      chosen: widget.chosen != null,
      // The same widgets at every size (100% included), so a change never rebuilds the
      // Navigator from scratch.
      child: _Zoomed(zoom: percent / 100, child: widget.child),
    );
  }
}

enum _ZoomKey {
  larger,
  smaller,
  reset;

  /// Keys by meaning first (any keyboard layout), then by position (layouts where those keys
  /// type other characters, like some Arabic ones).
  static _ZoomKey? of(KeyEvent e) {
    final LogicalKeyboardKey l = e.logicalKey;
    final PhysicalKeyboardKey p = e.physicalKey;
    final String? ch = e.character;
    if (l == LogicalKeyboardKey.equal ||
        l == LogicalKeyboardKey.add ||
        l == LogicalKeyboardKey.numpadAdd ||
        ch == '+' ||
        ch == '=' ||
        p == PhysicalKeyboardKey.equal ||
        p == PhysicalKeyboardKey.numpadAdd) {
      return _ZoomKey.larger;
    }
    if (l == LogicalKeyboardKey.minus ||
        l == LogicalKeyboardKey.numpadSubtract ||
        ch == '-' ||
        p == PhysicalKeyboardKey.minus ||
        p == PhysicalKeyboardKey.numpadSubtract) {
      return _ZoomKey.smaller;
    }
    if (l == LogicalKeyboardKey.digit0 ||
        l == LogicalKeyboardKey.numpad0 ||
        p == PhysicalKeyboardKey.digit0 ||
        p == PhysicalKeyboardKey.numpad0) {
      return _ZoomKey.reset;
    }
    return null;
  }
}

class _Zoomed extends StatelessWidget {
  const _Zoomed({required this.zoom, required this.child});

  final double zoom;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final MediaQueryData mq = MediaQuery.of(context);
        final Size full = constraints.hasBoundedWidth && constraints.hasBoundedHeight
            ? constraints.biggest
            : mq.size;
        final Size inner = full / zoom;
        return MediaQuery(
          data: mq.copyWith(
            size: inner,
            devicePixelRatio: mq.devicePixelRatio * zoom,
            padding: mq.padding / zoom,
            viewPadding: mq.viewPadding / zoom,
            viewInsets: mq.viewInsets / zoom,
            systemGestureInsets: mq.systemGestureInsets / zoom,
          ),
          // FittedBox scales the inner size up (or down) to exactly fill the window and maps
          // pointer positions back through the same transform. Physical top-left in both
          // directions: right-to-left layout happens inside the child and is untouched.
          child: FittedBox(
            fit: BoxFit.fill,
            alignment: Alignment.topLeft,
            child: SizedBox.fromSize(size: inner, child: child),
          ),
        );
      },
    );
  }
}
