import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:lucide_icons_flutter/lucide_icons_400.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/strings/devices_strings.dart';
import 'package:synapse/core/strings/gallery_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_gradient_badge.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/dev_gallery/presentation/sections/gallery_section.dart';

/// Glass (the four kinds at Full, Light and Off over a busy page), the gradient badge and the
/// hero thread, then Motion (the three durations on both curves, with the reduce switch).
class GlassSections extends StatelessWidget {
  const GlassSections({super.key});

  /// Specimen names of the tokens shown; fixed, not interface copy.
  static const String _badgeSample = 'A-27';

  static const List<(String, IconData)> _weights = <(String, IconData)>[
    ('w300', LucideIcons300.calendar),
    ('w400', LucideIcons400.calendar),
  ];

  static String _levelWord(EffectsLevel l) => switch (l) {
    EffectsLevel.full => DevicesStrings.thisPcEffectsFull.tr(),
    EffectsLevel.light => DevicesStrings.thisPcEffectsLight.tr(),
    EffectsLevel.off => DevicesStrings.thisPcEffectsOff.tr(),
  };

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        GallerySection(
          title: GalleryStrings.glass.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              Text(
                GalleryStrings.glassIntro.tr(),
                style: context.type.body.copyWith(color: context.colors.textSecondary),
              ),
              Wrap(
                spacing: AppSizes.s16,
                runSpacing: AppSizes.s16,
                children: <Widget>[
                  for (final EffectsLevel level in EffectsLevel.values)
                    GalleryExample(
                      label: _levelWord(level),
                      child: _GlassColumn(level: level),
                    ),
                ],
              ),
              Wrap(
                spacing: AppSizes.s16,
                runSpacing: AppSizes.s16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  const AppGradientBadge(text: _badgeSample),
                  // Icon weights side by side at 20 and 24 px (research R13): 300 is in use.
                  for (final (String, IconData) w in _weights) ...<Widget>[
                    Text(w.$1, style: context.type.mono),
                    Icon(w.$2, size: 20),
                    Icon(w.$2, size: 24),
                  ],
                  const SizedBox(width: AppSizes.s16),
                  const SizedBox(
                    width: 240,
                    child: AppCard(hero: true, child: Icon(AppIcons.info)),
                  ),
                ],
              ),
            ],
          ),
        ),
        const _MotionSection(),
      ],
    );
  }
}

/// The busy sample page and the four kinds laid over it, drawn at [level].
class _GlassColumn extends StatelessWidget {
  const _GlassColumn({required this.level});

  final EffectsLevel level;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool reduce = AppEffects.reduceMotionOf(context);
    return AppEffects(
      level: level,
      reduceMotion: reduce,
      child: SizedBox(
        width: 260,
        height: 420,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSizes.rLg),
          child: Stack(
            children: <Widget>[
              // The busy page: bands of colour and lines of text, so the blur has something to blur.
              Positioned.fill(
                child: Column(
                  children: <Widget>[
                    for (int i = 0; i < 12; i++)
                      Expanded(
                        child: ColoredBox(
                          color: c.chart[i % c.chart.length].withValues(alpha: 0.55),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(start: AppSizes.s8),
                              child: Text(
                                '${i + 1}0 · 1,${i + 1}00.00',
                                style: t.numeric(t.caption).copyWith(color: c.textPrimary),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(AppSizes.s12),
                child: Column(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    _Sample(kind: GlassKind.bar, label: GalleryStrings.glassBar.tr()),
                    _Sample(kind: GlassKind.panel, label: GalleryStrings.glassPanel.tr()),
                    _Sample(kind: GlassKind.pane, label: GalleryStrings.glassPane.tr()),
                    _Sample(kind: GlassKind.overlay, label: GalleryStrings.glassOverlay.tr()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sample extends StatelessWidget {
  const _Sample({required this.kind, required this.label});

  final GlassKind kind;
  final String label;

  @override
  Widget build(BuildContext context) {
    return AppGlass(
      kind: kind,
      radius: BorderRadius.circular(AppSizes.rMd),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: SizedBox(
        width: double.infinity,
        child: Text(label, style: context.type.label.copyWith(color: context.colors.textPrimary)),
      ),
    );
  }
}

/// Play button, reduce switch, the three durations on the standard curve and on the sheet curve,
/// and a card that enters.
class _MotionSection extends StatefulWidget {
  const _MotionSection();

  @override
  State<_MotionSection> createState() => _MotionSectionState();
}

class _MotionSectionState extends State<_MotionSection> {
  static const List<(String, Duration)> _durations = <(String, Duration)>[
    ('instant · 140 ms', AppMotion.instant),
    ('quick · 240 ms', AppMotion.quick),
    ('gentle · 420 ms', AppMotion.gentle),
  ];
  static const List<(String, Curve)> _curves = <(String, Curve)>[
    ('easeOut', AppMotion.easeOut),
    ('sheet', AppMotion.sheet),
  ];

  bool _run = false;
  bool _reduce = false;
  int _plays = 0;

  void _play() {
    setState(() {
      _run = false;
      _plays += 1;
    });
    // One frame later the bars grow from zero again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        setState(() => _run = true);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final EffectsLevel level = AppEffects.of(context).level;
    return GallerySection(
      title: GalleryStrings.motion.tr(),
      child: AppEffects(
        level: level,
        reduceMotion: _reduce || AppEffects.reduceMotionOf(context),
        child: Builder(
          builder: (BuildContext context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              Text(GalleryStrings.motionIntro.tr(), style: t.body.copyWith(color: c.textSecondary)),
              Row(
                spacing: AppSizes.s16,
                children: <Widget>[
                  AppButton(
                    label: GalleryStrings.motionPlay.tr(),
                    icon: AppIcons.add,
                    onPressed: _play,
                  ),
                  AppCheckbox(
                    label: DevicesStrings.thisPcReduceMotion.tr(),
                    value: _reduce,
                    onChanged: (bool v) => setState(() => _reduce = v),
                  ),
                ],
              ),
              for (final (String, Curve) curve in _curves)
                for (final (String, Duration) d in _durations)
                  Row(
                    spacing: AppSizes.s12,
                    children: <Widget>[
                      SizedBox(
                        width: 200,
                        child: Text(
                          '${curve.$1} · ${d.$1}',
                          style: t.mono.copyWith(color: c.textSecondary),
                        ),
                      ),
                      Expanded(
                        child: Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FractionallySizedBox(
                            widthFactor: 1,
                            child: LayoutBuilder(
                              builder: (BuildContext context, BoxConstraints box) =>
                                  AnimatedContainer(
                                    duration: AppMotion.of(context, d.$2),
                                    curve: AppMotion.curveOf(context, curve.$2),
                                    height: AppSizes.s12,
                                    width: _run ? box.maxWidth : 0,
                                    alignment: AlignmentDirectional.centerStart,
                                    decoration: BoxDecoration(
                                      color: c.accent,
                                      borderRadius: BorderRadius.circular(AppSizes.rXs),
                                    ),
                                  ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
              KeyedSubtree(
                key: ValueKey<int>(_plays),
                child: TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0, end: 1),
                  duration: AppMotion.fade(context, AppMotion.gentle),
                  curve: AppMotion.curveOf(context, AppMotion.sheet),
                  builder: (BuildContext context, double v, Widget? child) => Opacity(
                    opacity: v.clamp(0.0, 1.0),
                    child: AppEffects.reduceMotionOf(context)
                        ? child
                        : Transform.translate(
                            offset: Offset(0, AppMotion.pageRise * (1 - v)),
                            child: child,
                          ),
                  ),
                  child: AppCard(child: Text(GalleryStrings.motionCard.tr(), style: t.subtitle)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
