import 'dart:typed_data';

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

/// The product's name: a brand, never translated or transliterated (review D item 8).
abstract final class BrandConstants {
  static const String productName = 'BondX';

  /// The name inside a sentence of either direction, kept whole (first-strong isolate).
  static const String isolated = '\u2068$productName\u2069';
}

/// Which brand the start panel shows (review D item 8).
sealed class LockBrand {
  const LockBrand();
}

/// A PC that belongs to no clinic yet: the product, for a prospect or an owner deciding.
class ProductBrand extends LockBrand {
  const ProductBrand();
}

/// A clinic's PC: its name, logo and branch, a greeting and whether this PC is up to date.
class ClinicBrand extends LockBrand {
  const ClinicBrand({
    required this.name,
    this.branchName,
    this.logo,
    this.greeting = '',
    this.syncLine,
    this.syncOnline = true,
    this.dailyIndex = 0,
  });

  final String name;
  final String? branchName;

  /// The cached logo (never fetched here); null or empty shows the first letter.
  final Future<List<int>?> Function()? logo;

  /// "Good morning" / "Good evening", by the clinic's time.
  final String greeting;

  /// "Up to date · 5 min ago" or "Working offline"; null hides the line.
  final String? syncLine;
  final bool syncOnline;

  /// Which of the daily lines shows (one per clinic day).
  final int dailyIndex;
}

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
    this.brand,
    required this.child,
    this.intro,
    this.topEnd,
    this.leading,
    super.key,
  });

  /// The name above the card on a narrow window (the product or the clinic name).
  final String heading;
  final String title;

  /// The start panel on wide windows; null shows the clinic panel for [heading].
  final LockBrand? brand;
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
                Expanded(
                  flex: 5,
                  child: _BrandPanel(brand: brand ?? ClinicBrand(name: heading)),
                ),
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
                      Center(
                        child: BrandSymbol(height: AppSizes.s48, onDark: c.isDark),
                      ),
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

/// The start side on wide windows (review D item 8): the product panel for a PC that belongs to no clinic yet (a
/// prospect or an owner deciding), or the clinic's own panel on its lock screen (staff, many times a day).
class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.brand});

  final LockBrand brand;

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
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) => switch (brand) {
                  // Short windows clip instead of overflowing; the spacers need a bounded height.
                  final ClinicBrand b => ClipRect(
                    child: SingleChildScrollView(
                      physics: const NeverScrollableScrollPhysics(),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight),
                        child: IntrinsicHeight(child: _ClinicPanel(brand: b)),
                      ),
                    ),
                  ),
                  ProductBrand() => _ProductPanel(box: box),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The product panel: eyebrow, outcome headline, one line, four proof points, the trust line. The BondX lockup
/// says the name; it is never translated or repeated.
class _ProductPanel extends StatelessWidget {
  const _ProductPanel({required this.box});

  final BoxConstraints box;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool grid = box.maxWidth >= 560 - 2 * AppSizes.s48;
    final List<Widget> proofs = <Widget>[
      _Promise(
        icon: AppIcons.syncOffline,
        title: AuthStrings.brandOfflineTitle.tr(),
        text: AuthStrings.brandOfflineBody.tr(),
      ),
      _Promise(
        icon: AppIcons.money,
        title: AuthStrings.brandMoneyTitle.tr(),
        text: AuthStrings.brandMoneyBody.tr(),
      ),
      _Promise(
        icon: AppIcons.reports,
        title: AuthStrings.brandGrowthTitle.tr(),
        text: AuthStrings.brandGrowthBody.tr(),
      ),
      _Promise(
        icon: AppIcons.privacy,
        title: AuthStrings.brandTeamTitle.tr(),
        text: AuthStrings.brandTeamBody.tr(),
      ),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const BrandLockup(height: AppSizes.s48, onDark: true),
        Expanded(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints m) {
              // Proof points from 560 px of height, the vault figure from 720 (it never pushes the words out).
              final bool points = m.maxHeight >= 560;
              final double figure = m.maxHeight >= 720 ? m.maxHeight * 0.3 : 0;
              return ClipRect(
                child: SingleChildScrollView(
                  physics: const NeverScrollableScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: m.maxHeight),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          AuthStrings.brandEyebrow.tr(),
                          style: context.type.label.copyWith(color: c.signal, letterSpacing: 0.5),
                        ),
                        const SizedBox(height: AppSizes.s12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 460),
                          child: Semantics(
                            header: true,
                            child: Text(
                              AuthStrings.brandHeadline.tr(),
                              style: context.type.display.copyWith(
                                color: c.onRailStrong,
                                fontSize: 40,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: AppSizes.s12),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: Text(
                            AuthStrings.brandSubline.tr(),
                            style: context.type.subtitle.copyWith(color: c.onRail),
                          ),
                        ),
                        if (points) ...<Widget>[
                          const SizedBox(height: AppSizes.s32),
                          if (grid)
                            Column(
                              spacing: AppSizes.s16,
                              children: <Widget>[
                                for (int i = 0; i < proofs.length; i += 2)
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    spacing: AppSizes.s24,
                                    children: <Widget>[
                                      Expanded(child: proofs[i]),
                                      Expanded(child: proofs[i + 1]),
                                    ],
                                  ),
                              ],
                            )
                          else
                            Column(spacing: AppSizes.s16, children: proofs),
                        ],
                        // The vault walks through its answer by itself (the lock screen is one of the three
                        // places a figure plays, FR-040); kept small so the copy leads.
                        if (figure >= 140)
                          ExcludeSemantics(
                            child: Align(
                              alignment: AlignmentDirectional.bottomEnd,
                              child: HairlineFigure(
                                kind: HairlineFigureKind.vault,
                                play: true,
                                plate: c.rail,
                                colors: AppColors.dark.hairline,
                                maxWidth: (figure * 1.25).clamp(0, AppSizes.figureMaxWidth),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: AppSizes.s16),
        Text(
          AuthStrings.brandTrust.tr(),
          style: context.type.caption.copyWith(color: c.onRail.withValues(alpha: 0.7)),
        ),
      ],
    );
  }
}

/// The clinic panel: its logo and name, a greeting, "ready for today", whether this PC is up to date, one line
/// of the day, and "Runs on BondX". No patient data: the lock screen stays private.
class _ClinicPanel extends StatelessWidget {
  const _ClinicPanel({required this.brand});

  final ClinicBrand brand;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    const List<String> daily = <String>[
      AuthStrings.brandDaily1,
      AuthStrings.brandDaily2,
      AuthStrings.brandDaily3,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ClinicLogo(name: brand.name, logo: brand.logo, size: 56),
        const SizedBox(height: AppSizes.s16),
        Semantics(
          header: true,
          child: Text(
            brand.name,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.type.display.copyWith(color: c.onRailStrong, fontSize: 40),
          ),
        ),
        if (brand.branchName != null && brand.branchName!.isNotEmpty) ...<Widget>[
          const SizedBox(height: AppSizes.s4),
          Text(
            AuthStrings.brandClinicBranch.tr(args: <String>[brand.branchName!]),
            style: context.type.subtitle.copyWith(color: c.onRail),
          ),
        ],
        const Spacer(),
        if (brand.greeting.isNotEmpty) ...<Widget>[
          Text(brand.greeting, style: context.type.headline.copyWith(color: c.onRailStrong)),
          const SizedBox(height: AppSizes.s8),
        ],
        Text(AuthStrings.brandReady.tr(), style: context.type.subtitle.copyWith(color: c.onRail)),
        if (brand.syncLine != null) ...<Widget>[
          const SizedBox(height: AppSizes.s16),
          _SyncLine(text: brand.syncLine!, online: brand.syncOnline),
        ],
        const SizedBox(height: AppSizes.s24),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Text(
            daily[brand.dailyIndex % daily.length].tr(),
            style: context.type.body.copyWith(color: c.onRail),
          ),
        ),
        const Spacer(),
        Row(
          spacing: AppSizes.s8,
          children: <Widget>[
            Text(
              AuthStrings.brandPoweredBy.tr(args: <String>['']).trim(),
              style: context.type.caption.copyWith(color: c.onRail.withValues(alpha: 0.7)),
            ),
            const BrandLockup(height: 20, onDark: true),
          ],
        ),
      ],
    );
  }
}

/// "Up to date · 5 min ago" or "Working offline", with a dot.
class _SyncLine extends StatelessWidget {
  const _SyncLine({required this.text, required this.online});

  final String text;
  final bool online;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.s12, vertical: AppSizes.s8),
      decoration: BoxDecoration(
        color: c.onRailStrong.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(AppSizes.rFull),
        border: Border.all(color: c.onRailStrong.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSizes.s8,
        children: <Widget>[
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: online ? c.success : c.warning,
            ),
          ),
          Flexible(
            child: Text(text, style: context.type.caption.copyWith(color: c.onRailStrong)),
          ),
        ],
      ),
    );
  }
}

/// The clinic's logo on a light rounded plate (a dark-on-transparent logo stays readable on the rail), or its
/// first letter while there is none. Never waits on the network: the cached copy or the letter.
class ClinicLogo extends StatelessWidget {
  const ClinicLogo({required this.name, required this.size, this.logo, super.key});

  final String name;
  final double size;
  final Future<List<int>?> Function()? logo;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String letter = name.trim().isEmpty ? '·' : name.trim().characters.first.toUpperCase();
    final Widget monogram = Center(
      child: Text(letter, style: context.type.headline.copyWith(color: c.rail)),
    );
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(AppSizes.s4),
        decoration: BoxDecoration(
          color: c.onRailStrong,
          borderRadius: BorderRadius.circular(AppSizes.rLg),
        ),
        child: logo == null
            ? monogram
            : FutureBuilder<List<int>?>(
                future: logo!(),
                builder: (BuildContext context, AsyncSnapshot<List<int>?> snap) {
                  final List<int>? bytes = snap.data;
                  if (bytes == null || bytes.isEmpty) {
                    return monogram;
                  }
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(AppSizes.rMd),
                    child: Image.memory(
                      Uint8List.fromList(bytes),
                      fit: BoxFit.contain,
                      errorBuilder: (_, _, _) => monogram,
                    ),
                  );
                },
              ),
      ),
    );
  }
}

/// One proof point: its icon in a soft tile, a title and one line.
class _Promise extends StatelessWidget {
  const _Promise({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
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
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSizes.s4,
            children: <Widget>[
              Text(title, style: context.type.bodyStrong.copyWith(color: c.onRailStrong)),
              Text(text, style: context.type.body.copyWith(color: c.onRail)),
            ],
          ),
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
