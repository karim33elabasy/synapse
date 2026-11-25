import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_gradients.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';

/// Which glass surface: a card [panel], the top [bar], a side [pane] or a floating [overlay]
/// (dialog, side sheet, menu, search, toast, lock card). Only an overlay can blur what is behind it.
enum GlassKind { panel, bar, pane, overlay }

/// Counts the blurred regions mounted at once and refuses a third: it draws as the Light level
/// (a 92% opaque fill) instead, so the frame budget holds (specs/020 research R4, FR-014).
abstract class GlassGuard {
  static const int maxBlurred = 2;
  static int _blurred = 0;

  /// How many blurred regions are mounted now (tests and the gallery).
  static int get blurredCount => _blurred;

  static bool claim() {
    if (_blurred >= maxBlurred) {
      assert(() {
        debugPrint('GlassGuard: a third blurred region was drawn without blur.');
        return true;
      }());
      return false;
    }
    _blurred += 1;
    return true;
  }

  static void release() {
    if (_blurred > 0) {
      _blurred -= 1;
    }
  }

  @visibleForTesting
  static void debugReset() => _blurred = 0;
}

/// The fill of an input: translucent on glass, the solid `surface` at the Off level.
Color glassInputFill(BuildContext context, {bool enabled = true}) {
  final AppColors c = context.colors;
  if (!enabled) {
    return c.surfaceSunken;
  }
  return AppEffects.of(context).level == EffectsLevel.off ? c.surface : c.glassFillStrong;
}

/// The Obsidian Glass surface (specs/020 contracts section 2.1, research R4).
///
/// [GlassKind.panel], [GlassKind.bar] and [GlassKind.pane] are a translucent token fill, a 1-px
/// light line along the top edge, a border and a long soft shadow: never a blur (what is behind a
/// card is only the canvas, so a blur would change nothing and cost every frame).
/// [GlassKind.overlay] blurs the page behind it at the Full level only; Light draws the same fill
/// 92% opaque, Off a solid raised surface. At Off every kind is a solid surface with a border.
///
/// [solid] forces the solid look at every level: a data surface (table, list, form) inside glass
/// paints solid (FR-014). [thread] draws the 2-px brand gradient line on top (one per screen).
class AppGlass extends StatefulWidget {
  const AppGlass({
    required this.child,
    this.kind = GlassKind.panel,
    this.radius,
    this.padding,
    this.thread = false,
    this.solid = false,
    this.shadowLevel,
    super.key,
  });

  final Widget child;
  final GlassKind kind;

  /// The corner radius; `rLg` for a panel, `rXl` for an overlay, none for a bar and a pane.
  final BorderRadiusGeometry? radius;
  final EdgeInsetsGeometry? padding;

  /// The brand gradient thread along the top edge (the one hero card of a screen).
  final bool thread;

  /// Paints the solid `surface` (or `surfaceRaised` for an overlay) at every effects level.
  final bool solid;

  /// Depth 1 to 3 of the shadow; a panel 1, an overlay 3, a bar and a pane none.
  final int? shadowLevel;

  @override
  State<AppGlass> createState() => _AppGlassState();
}

class _AppGlassState extends State<AppGlass> {
  bool _holding = false;

  @override
  void dispose() {
    if (_holding) {
      GlassGuard.release();
      _holding = false;
    }
    super.dispose();
  }

  /// Claims or gives back this region's blur slot for the current build.
  bool _blurNow(bool wanted) {
    if (wanted && !_holding) {
      _holding = GlassGuard.claim();
    } else if (!wanted && _holding) {
      GlassGuard.release();
      _holding = false;
    }
    return _holding;
  }

  BorderRadiusGeometry get _radius =>
      widget.radius ??
      switch (widget.kind) {
        GlassKind.panel => BorderRadius.circular(AppSizes.rLg),
        GlassKind.overlay => BorderRadius.circular(AppSizes.rXl),
        GlassKind.bar || GlassKind.pane => BorderRadius.zero,
      };

  List<BoxShadow> _shadows(AppColors c, {required bool solid}) {
    final int level =
        widget.shadowLevel ??
        switch (widget.kind) {
          GlassKind.panel => 1,
          GlassKind.overlay => 3,
          GlassKind.bar || GlassKind.pane => 0,
        };
    return switch (level) {
      1 => AppShadows.level1(c, solid: solid),
      2 => AppShadows.level2(c, solid: solid),
      3 => AppShadows.level3(c, solid: solid),
      _ => const <BoxShadow>[],
    };
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppEffects fx = AppEffects.of(context);
    final bool off = fx.level == EffectsLevel.off || widget.solid;
    final bool overlay = widget.kind == GlassKind.overlay;
    final bool blur = _blurNow(overlay && !off && fx.blurAllowed);
    final BorderRadiusGeometry radius = _radius;
    final Color fill = switch (widget.kind) {
      _ when off => overlay ? c.surfaceRaised : c.surface,
      GlassKind.panel => c.glassFill,
      GlassKind.bar => c.topBarFill,
      GlassKind.pane => c.paneFill,
      GlassKind.overlay => blur ? c.overlayFill : c.overlayFillOpaque,
    };
    final double inset = _cornerInset(context, radius);
    final Widget body = Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: <Widget>[
        Padding(padding: widget.padding ?? EdgeInsets.zero, child: widget.child),
        if (!off)
          PositionedDirectional(
            top: 0,
            start: inset,
            end: inset,
            height: 1,
            child: IgnorePointer(child: ColoredBox(color: c.glassHighlight)),
          ),
        if (widget.thread)
          PositionedDirectional(
            top: -AppSizes.heroThread / 2,
            start: AppSizes.s16,
            end: AppSizes.s16,
            height: AppSizes.heroThread,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: AppGradients.brand(c),
                  borderRadius: BorderRadius.circular(AppSizes.heroThread),
                ),
              ),
            ),
          ),
      ],
    );
    final BoxDecoration face = BoxDecoration(
      color: fill,
      borderRadius: radius,
      // A bar only has its bottom line (the page runs under no other edge of it).
      border: widget.kind == GlassKind.bar
          ? Border(bottom: BorderSide(color: c.border))
          : Border.all(color: c.border),
    );
    final TextDirection dir = Directionality.maybeOf(context) ?? TextDirection.ltr;
    // The shadow is painted outside the box only: a translucent fill must not show it through.
    final List<BoxShadow> shadows = _shadows(c, solid: off);
    final Widget shadow = shadows.isEmpty
        ? const SizedBox.shrink()
        : Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: OutsideShadowPainter(shadows: shadows, radius: radius.resolve(dir)),
              ),
            ),
          );
    if (!blur) {
      return Stack(
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: <Widget>[
          if (shadows.isNotEmpty) shadow,
          DecoratedBox(decoration: face, child: body),
        ],
      );
    }
    return Stack(
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: <Widget>[
        if (shadows.isNotEmpty) shadow,
        ClipRRect(
          borderRadius: radius,
          child: BackdropFilter.grouped(
            filter: ui.ImageFilter.compose(
              outer: ui.ImageFilter.blur(
                sigmaX: AppSizes.glassBlurSigma,
                sigmaY: AppSizes.glassBlurSigma,
                tileMode: TileMode.clamp,
              ),
              inner: const ColorFilter.matrix(_saturate16),
            ),
            child: DecoratedBox(decoration: face, child: body),
          ),
        ),
      ],
    );
  }

  static double _cornerInset(BuildContext context, BorderRadiusGeometry radius) {
    final TextDirection dir = Directionality.maybeOf(context) ?? TextDirection.ltr;
    return radius.resolve(dir).topLeft.x;
  }
}

/// Paints [shadows] around a rounded rectangle and nowhere inside it (a CSS box-shadow: a
/// translucent fill must not show its own glow through).
class OutsideShadowPainter extends CustomPainter {
  const OutsideShadowPainter({required this.shadows, required this.radius});

  final List<BoxShadow> shadows;
  final BorderRadius radius;

  @override
  void paint(Canvas canvas, Size size) {
    final RRect box = radius.toRRect(Offset.zero & size);
    final Path outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect((Offset.zero & size).inflate(400))
      ..addRRect(box);
    canvas
      ..save()
      ..clipPath(outside);
    for (final BoxShadow s in shadows) {
      canvas.drawRRect(
        box.shift(s.offset).inflate(s.spreadRadius),
        Paint()
          ..color = s.color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(OutsideShadowPainter old) =>
      old.radius != radius || !listEquals(old.shadows, shadows);
}

/// Saturation 1.6 (the direction page's `saturate(160%)`), Rec. 709 luminance weights.
const List<double> _saturate16 = <double>[
  1.4724, -0.4291, -0.0433, 0, 0, //
  -0.1276, 1.1709, -0.0433, 0, 0, //
  -0.1276, -0.4291, 1.5567, 0, 0, //
  0, 0, 0, 1, 0, //
];
