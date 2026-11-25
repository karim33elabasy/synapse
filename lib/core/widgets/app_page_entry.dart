import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';

/// The page entrance of the shell (specs/020 FR-027): when [entryKey] changes (the route), the
/// page fades in over `quick` while rising [AppMotion.pageRise] pixels, and at the Full effects
/// level also comes into focus from [AppMotion.blurInSigma] to none. Under reduce motion it only
/// fades (a fade is not movement). The first page the shell shows is not animated, and the child
/// is never rebuilt into another place: only the paint changes.
class AppPageEntry extends StatefulWidget {
  const AppPageEntry({required this.entryKey, required this.child, super.key});

  final Object entryKey;
  final Widget child;

  @override
  State<AppPageEntry> createState() => _AppPageEntryState();
}

class _AppPageEntryState extends State<AppPageEntry> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: AppMotion.quick,
    value: 1,
  );

  @override
  void didUpdateWidget(AppPageEntry old) {
    super.didUpdateWidget(old);
    if (old.entryKey != widget.entryKey) {
      _controller.duration = AppMotion.fade(context, AppMotion.quick);
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppEffects fx = AppEffects.of(context);
    final Curve curve = AppMotion.curveOf(context, AppMotion.easeOut);
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double t = curve.transform(_controller.value);
        final double sigma = fx.blurAllowed ? AppMotion.blurInSigma * (1 - t) : 0;
        final double rise = fx.reduceMotion ? 0 : AppMotion.pageRise * (1 - t);
        return Opacity(
          opacity: t.clamp(0.0, 1.0),
          child: Transform.translate(
            offset: Offset(0, rise),
            child: ImageFiltered(
              enabled: sigma > 0.01,
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
              child: child,
            ),
          ),
        );
      },
    );
  }
}
