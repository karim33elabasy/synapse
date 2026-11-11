import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_sizes.dart';

/// Desktop (mouse) or touch density (docs/DESIGN_SYSTEM.md 5.3). Follows the last pointer
/// used, and defaults to touch below the tablet breakpoint width of 900.
class AppDensity extends InheritedWidget {
  const AppDensity({required this.isTouch, required super.child, super.key});

  final bool isTouch;

  static bool isTouchOf(BuildContext context) {
    final AppDensity? d = context
        .dependOnInheritedWidgetOfExactType<AppDensity>();
    return d?.isTouch ?? false;
  }

  static double controlHeight(BuildContext context) =>
      isTouchOf(context) ? AppSizes.controlTouch : AppSizes.controlDesktop;

  static double rowHeight(BuildContext context) =>
      isTouchOf(context) ? AppSizes.rowTouch : AppSizes.rowDesktop;

  static double iconSize(BuildContext context) =>
      isTouchOf(context) ? AppSizes.iconTouch : AppSizes.iconDesktop;

  @override
  bool updateShouldNotify(AppDensity oldWidget) => oldWidget.isTouch != isTouch;
}

/// Tracks the last pointer kind and provides [AppDensity] below it.
class DensityScope extends StatefulWidget {
  const DensityScope({required this.child, super.key});

  final Widget child;

  @override
  State<DensityScope> createState() => _DensityScopeState();
}

class _DensityScopeState extends State<DensityScope> {
  bool? _touchPointer;

  @override
  Widget build(BuildContext context) {
    final bool narrow = MediaQuery.sizeOf(context).width < AppSizes.bpDesktop;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (PointerDownEvent e) {
        final bool touch =
            e.kind == PointerDeviceKind.touch ||
            e.kind == PointerDeviceKind.stylus;
        if (touch != _touchPointer) {
          setState(() => _touchPointer = touch);
        }
      },
      child: AppDensity(isTouch: _touchPointer ?? narrow, child: widget.child),
    );
  }
}
