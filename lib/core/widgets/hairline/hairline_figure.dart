// Hairline © Lucas Marques, MIT. The widget around the ported figures of @lucasmarkes/hairline 0.5.1.

import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/widgets/hairline/figures/hub.dart';
import 'package:synapse/core/widgets/hairline/figures/phone.dart';
import 'package:synapse/core/widgets/hairline/figures/plot.dart';
import 'package:synapse/core/widgets/hairline/figures/terrain.dart';
import 'package:synapse/core/widgets/hairline/figures/vault.dart';
import 'package:synapse/core/widgets/hairline/hairline_clock.dart';
import 'package:synapse/core/widgets/hairline/hairline_painter.dart';
import 'package:synapse/core/widgets/hairline/hairline_scene.dart';
import 'package:synapse/core/widgets/hairline/hairline_stage.dart';

/// The five Hairline figures of the app.
enum HairlineFigureKind {
  terrain(TerrainFigure(), CommonStrings.hairlineTerrain),
  vault(VaultFigure(), CommonStrings.hairlineVault),
  phone(PhoneFigure(), CommonStrings.hairlinePhone),
  hub(HubFigure(), CommonStrings.hairlineHub),
  plot(PlotFigure(), CommonStrings.hairlinePlot);

  const HairlineFigureKind(this.spec, this.descriptionKey);

  final HairlineFigureSpec spec;

  /// The translation key of the figure's accessible description.
  final String descriptionKey;
}

/// A line figure that answers the pointer: a friendly drawing for an empty moment (an empty
/// state, the lock screen, a hero). Never place it on a screen that shows data.
///
/// - [plate] must be the solid colour of the surface the figure sits on (a token, never a guess):
///   plates are filled with it, so the figure hides what is behind its own faces and nothing else.
/// - [play] makes the figure walk through its answer by itself until the pointer arrives; it is
///   used on the lock screen, onboarding and section heroes only. Without it the figure rests and
///   answers the pointer.
/// - Under reduced motion or the Off effects level the figure keeps its rest pose, answers the
///   pointer without springs and never plays.
class HairlineFigure extends StatefulWidget {
  const HairlineFigure({
    required this.kind,
    this.intensity,
    this.play = false,
    this.label,
    this.plate,
    this.colors,
    this.maxWidth = AppSizes.figureMaxWidth,
    super.key,
  });

  final HairlineFigureKind kind;

  /// 0 (subtle) to 1 (strong); the figure's own default when null (0.5; the vault 0.7).
  final double? intensity;
  final bool play;

  /// The accessible description; the figure's own sentence when null.
  final String? label;

  /// The colour of the surface beneath; the card surface when null.
  final Color? plate;

  /// The four stroke colours; the theme's `hairline` tokens when null. A figure on a surface that
  /// is dark in both themes (the lock screen's brand panel) takes the dark palette.
  final HairlineColors? colors;
  final double maxWidth;

  @override
  State<HairlineFigure> createState() => _HairlineFigureState();
}

class _HairlineFigureState extends State<HairlineFigure> with SingleTickerProviderStateMixin {
  HairlineClockHost? _ownClock;
  HairlineClockHost? _host;
  HairlineScene? _scene;
  HairlineEnv? _env;
  HairlineEngine? _engine;
  HairlineTour? _tour;
  Timer? _leaveTimer;
  bool _reduced = false;
  bool _visible = true;

  double get _intensity => widget.intensity ?? widget.kind.spec.defaultIntensity;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final AppEffects effects = AppEffects.of(context);
    final bool reduced = AppEffects.reduceMotionOf(context) || effects.level == EffectsLevel.off;
    final bool changed = reduced != _reduced;
    _reduced = reduced;
    final HairlineClockHost host =
        HairlineClockScope.maybeOf(context) ?? (_ownClock ??= HairlineClockHost(this));
    if (_engine == null) {
      _mount(host);
    } else if (changed) {
      _env?.wakeAll();
    }
    final bool visible = TickerMode.valuesOf(context).enabled;
    if (visible != _visible) {
      _visible = visible;
      _env?.setVisible(visible);
    }
  }

  void _mount(HairlineClockHost host) {
    _host = host;
    final HairlineScene scene = HairlineScene(timeMs: host.loop.timeMs);
    final HairlineEnv env = HairlineEnv(
      scene: scene,
      loop: host.loop,
      isReduced: () => _reduced,
      keepFades: true,
    );
    _scene = scene;
    _env = env;
    final HairlineFigureSpec spec = widget.kind.spec;
    _engine = spec.mount(env, spec.parameter(_intensity));
    if (widget.play) {
      _startTour();
    }
  }

  void _startTour() {
    _tour ??= HairlineTour(_env!, _engine!, widget.kind.spec.tour);
  }

  void _stopTour() {
    _tour?.stop();
    _tour = null;
  }

  @override
  void didUpdateWidget(HairlineFigure old) {
    super.didUpdateWidget(old);
    if (old.kind != widget.kind) {
      _teardown();
      _mount(_host!);
      return;
    }
    if (old.intensity != widget.intensity) {
      _engine?.setValue(widget.kind.spec.parameter(_intensity));
    }
    if (old.play != widget.play) {
      widget.play ? _startTour() : _stopTour();
    }
  }

  void _teardown() {
    _leaveTimer?.cancel();
    _stopTour();
    _engine?.dispose();
    _engine = null;
    _env = null;
    _scene = null;
  }

  @override
  void dispose() {
    _teardown();
    _ownClock?.dispose();
    super.dispose();
  }

  Offset _toBox(Offset local, Size size) =>
      Offset(local.dx / size.width * hairlineBoxWidth, local.dy / size.height * hairlineBoxHeight);

  void _move(Offset local, Size size) {
    _leaveTimer?.cancel();
    _tour?.hold();
    final Offset p = _toBox(local, size);
    _engine?.pointerMove(p.dx, p.dy);
  }

  void _leave({required bool mouse}) {
    _leaveTimer?.cancel();
    void go() {
      _engine?.pointerLeave();
      _tour?.release();
    }

    if (mouse) {
      go();
    } else {
      _leaveTimer = Timer(const Duration(milliseconds: 1400), go);
    }
  }

  @override
  Widget build(BuildContext context) {
    assert(() {
      bool onData = false;
      context.visitAncestorElements((Element e) {
        final String name = e.widget.runtimeType.toString();
        if (name.startsWith('AppTable') || name.startsWith('AppTreeTable')) {
          onData = true;
          return false;
        }
        return true;
      });
      if (onData) {
        throw FlutterError(
          'A HairlineFigure is inside a data table. Figures belong to empty moments only '
          '(specs/020 FR-036): remove it or use the empty state\'s icon.',
        );
      }
      return true;
    }());
    final AppColors c = context.colors;
    final HairlineScene scene = _scene!;
    final String label = widget.label ?? widget.kind.descriptionKey.tr();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: widget.maxWidth),
      child: AspectRatio(
        aspectRatio: hairlineBoxWidth / hairlineBoxHeight,
        child: Semantics(
          image: true,
          label: label,
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) {
                final Size size = box.biggest;
                return MouseRegion(
                  onHover: (PointerHoverEvent e) => _move(e.localPosition, size),
                  onExit: (_) => _leave(mouse: true),
                  child: Listener(
                    onPointerDown: (PointerDownEvent e) {
                      if (e.kind != PointerDeviceKind.mouse) _move(e.localPosition, size);
                    },
                    onPointerMove: (PointerMoveEvent e) {
                      if (e.kind != PointerDeviceKind.mouse) _move(e.localPosition, size);
                    },
                    onPointerUp: (PointerUpEvent e) {
                      if (e.kind != PointerDeviceKind.mouse) _leave(mouse: false);
                    },
                    onPointerCancel: (PointerCancelEvent e) {
                      if (e.kind != PointerDeviceKind.mouse) _leave(mouse: false);
                    },
                    child: RepaintBoundary(
                      child: CustomPaint(
                        size: size,
                        painter: HairlinePainter(
                          scene: scene,
                          colors: widget.colors ?? c.hairline,
                          plate: widget.plate ?? c.surface,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

/// A [HairlineFigure] in a rounded, bordered frame on the card surface with a caption line
/// beneath: the hero of an onboarding screen (set-up, ready, practice run). It plays by itself
/// (specs/020 FR-040) unless motion is reduced.
class HairlineHero extends StatelessWidget {
  const HairlineHero({required this.kind, this.width = 220, super.key});

  final HairlineFigureKind kind;
  final double width;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: BorderRadius.circular(AppSizes.rXl),
          border: Border.all(color: c.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSizes.rXl),
          child: HairlineFigure(kind: kind, play: true, plate: c.surface, maxWidth: width),
        ),
      ),
    );
  }
}
