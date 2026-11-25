import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/auth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_ambient_canvas.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/brand_logo.dart';
import 'package:synapse/core/widgets/hairline/hairline_figure.dart';

/// The full-window frame of every screen shown while nobody is working: sign-in, set-up and
/// the lock screen. It is opaque: nothing of the app underneath shows through (privacy:
/// content is hidden, not blurred). [heading] is the product or the clinic name; [topEnd]
/// holds the language switch; [leading] sits above the title inside the card (for example
/// the avatar of the person typing their PIN).
///
/// On a wide window (at least [AppSizes.bpDesktop]) a brand panel fills the start side and
/// the card sits on the end side; on a narrow one the brand mark and heading sit above the
/// card. Each new step fades in gently (no motion when the system asks for less).
class AppLockScreen extends StatelessWidget {
  const AppLockScreen({
    required this.heading,
    required this.title,
    required this.child,
    this.intro,
    this.topEnd,
    this.leading,
    super.key,
  });

  final String heading;
  final String title;
  final String? intro;
  final Widget child;
  final Widget? topEnd;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Material(
      color: c.canvas,
      child: AppAmbientCanvas(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints box) {
            final bool wide = box.maxWidth >= AppSizes.bpDesktop;
            final Widget form = _FormSide(
              wide: wide,
              heading: heading,
              topEnd: topEnd,
              card: _LockCard(title: title, intro: intro, leading: leading, child: child),
            );
            if (!wide) {
              return SafeArea(child: form);
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Expanded(flex: 5, child: _BrandPanel(heading: heading)),
                Expanded(flex: 6, child: SafeArea(child: form)),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// The end side: the language switch on top and the card centred below it.
class _FormSide extends StatelessWidget {
  const _FormSide({required this.wide, required this.heading, required this.card, this.topEnd});

  final bool wide;
  final String heading;
  final Widget card;
  final Widget? topEnd;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      children: <Widget>[
        if (topEnd != null)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Padding(padding: const EdgeInsets.all(AppSizes.s16), child: topEnd),
          )
        else
          const SizedBox(height: AppSizes.s16 + AppSizes.s40),
        Expanded(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSizes.s24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: AppSizes.sheetNarrow),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    if (!wide) ...<Widget>[
                      const Center(child: BrandSymbol(height: AppSizes.s48)),
                      const SizedBox(height: AppSizes.s16),
                      Text(
                        heading,
                        textAlign: TextAlign.center,
                        style: context.type.display.copyWith(color: c.textPrimary),
                      ),
                      const SizedBox(height: AppSizes.s24),
                    ],
                    card,
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The raised card holding the step: optional leading, title, intro and the step's content.
class _LockCard extends StatelessWidget {
  const _LockCard({required this.title, required this.child, this.intro, this.leading});

  final String title;
  final String? intro;
  final Widget? leading;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return AppGlass(
      kind: GlassKind.overlay,
      shadowLevel: 2,
      padding: const EdgeInsets.all(AppSizes.s32),
      child: AnimatedSize(
        duration: AppMotion.of(context, AppMotion.gentle),
        curve: AppMotion.emphasized,
        alignment: AlignmentDirectional.topCenter,
        child: _StepEntrance(
          // A new title is a new step: it enters again. The same step keeps its state.
          key: ValueKey<String>(title),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              if (leading != null) ...<Widget>[
                Align(alignment: AlignmentDirectional.centerStart, child: leading),
                const SizedBox(height: AppSizes.s16),
              ],
              Text(title, style: context.type.headline.copyWith(color: c.textPrimary)),
              if (intro != null) ...<Widget>[
                const SizedBox(height: AppSizes.s8),
                Text(intro!, style: context.type.body.copyWith(color: c.textSecondary)),
              ],
              const SizedBox(height: AppSizes.s24),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades the step in with a short rise. Only the new step is built (no copy of the old one
/// stays on screen), so keys inside the step stay unique.
class _StepEntrance extends StatelessWidget {
  const _StepEntrance({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: 1),
      duration: AppMotion.of(context, AppMotion.gentle),
      curve: AppMotion.easeOut,
      child: child,
      builder: (BuildContext context, double t, Widget? child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * AppSizes.s8), child: child),
      ),
    );
  }
}

/// The start side on wide windows: the brand on the rail colour, the heading and what the
/// app promises on this PC.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.heading});

  final String heading;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    // A flat rail colour: the vault figure's plates are filled with it, so it must be one colour.
    return ColoredBox(
      color: c.rail,
      child: Stack(
        children: <Widget>[
          // Soft light in the corners; decoration only.
          PositionedDirectional(top: -160, end: -120, child: _Glow(color: c.signal, size: 420)),
          PositionedDirectional(
            bottom: -200,
            start: -140,
            child: _Glow(color: c.railActive, size: 480),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.s48),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const BrandLockup(height: AppSizes.s48, onDark: true),
                  const Spacer(),
                  Text(
                    heading,
                    style: context.type.display.copyWith(color: c.onRailStrong, fontSize: 40),
                  ),
                  const SizedBox(height: AppSizes.s12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Text(
                      AuthStrings.brandTagline.tr(),
                      style: context.type.subtitle.copyWith(color: c.onRail),
                    ),
                  ),
                  const SizedBox(height: AppSizes.s40),
                  _Promise(icon: AppIcons.chat, text: AuthStrings.brandOnePlace.tr()),
                  const SizedBox(height: AppSizes.s16),
                  _Promise(icon: AppIcons.reports, text: AuthStrings.brandWhereFrom.tr()),
                  const SizedBox(height: AppSizes.s16),
                  _Promise(icon: AppIcons.privacy, text: AuthStrings.brandOwnData.tr()),
                  // The vault walks through its answer by itself (the lock screen is one of the
                  // three places a figure plays, FR-040); a pointer over it takes the dial.
                  Expanded(
                    flex: 3,
                    child: LayoutBuilder(
                      builder: (BuildContext context, BoxConstraints box) {
                        final double w = (box.maxHeight * 1.25).clamp(0, AppSizes.figureMaxWidth);
                        if (w < 140) {
                          return const SizedBox.shrink();
                        }
                        return Align(
                          alignment: AlignmentDirectional.bottomEnd,
                          child: HairlineFigure(
                            kind: HairlineFigureKind.vault,
                            play: true,
                            plate: c.rail,
                            colors: AppColors.dark.hairline,
                            maxWidth: w,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One line of what the app promises, with its icon in a soft tile.
class _Promise extends StatelessWidget {
  const _Promise({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Row(
      children: <Widget>[
        Container(
          width: AppSizes.s40,
          height: AppSizes.s40,
          decoration: BoxDecoration(
            color: c.onRailStrong.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(AppSizes.rLg),
            border: Border.all(color: c.onRailStrong.withValues(alpha: 0.12)),
          ),
          child: Icon(icon, size: AppSizes.iconDesktop, color: c.signal),
        ),
        const SizedBox(width: AppSizes.s16),
        Flexible(
          child: Text(text, style: context.type.body.copyWith(color: c.onRail)),
        ),
      ],
    );
  }
}

/// A blurred circle of light (decoration on the brand panel).
class _Glow extends StatelessWidget {
  const _Glow({required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[color.withValues(alpha: 0.28), color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}
