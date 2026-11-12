import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Reports every pointer and key event to [onActivity] without consuming it. The idle lock
/// listens to it; nothing is read from the events.
class AppActivityDetector extends StatefulWidget {
  const AppActivityDetector({required this.onActivity, required this.child, super.key});

  final VoidCallback onActivity;
  final Widget child;

  @override
  State<AppActivityDetector> createState() => _AppActivityDetectorState();
}

class _AppActivityDetectorState extends State<AppActivityDetector> {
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

  bool _onKey(KeyEvent event) {
    widget.onActivity();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => widget.onActivity(),
      onPointerMove: (_) => widget.onActivity(),
      onPointerHover: (_) => widget.onActivity(),
      onPointerSignal: (_) => widget.onActivity(),
      child: widget.child,
    );
  }
}
