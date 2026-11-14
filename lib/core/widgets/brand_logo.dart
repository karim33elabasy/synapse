import 'package:flutter/material.dart';

/// The SYNAPSE brand images, drawn from `assets/images/brand/` (1x, 2.0x and 3.0x variants
/// from the brand kit in `assets/images/brandkit/`). The brand rules apply: never stretch,
/// rotate, recolour, shadow or outline the mark; only scale it by height.
abstract final class BrandAssets {
  static const String symbol = 'assets/images/brand/symbol.png';
  static const String wordmarkOnDark = 'assets/images/brand/wordmark_on_dark.png';
  static const String wordmarkOnLight = 'assets/images/brand/wordmark_on_light.png';

  /// Width over height of the trimmed images, so layout is right before they decode.
  static const double symbolAspect = 1016 / 1455;
  static const double wordmarkAspect = 998 / 157;
}

/// The gradient symbol on its own, sized by [height]. Decorative: screen readers skip it
/// (the product name is always written next to it or in the window title).
class BrandSymbol extends StatelessWidget {
  const BrandSymbol({required this.height, super.key});

  final double height;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Image.asset(
        BrandAssets.symbol,
        height: height,
        width: height * BrandAssets.symbolAspect,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// The SYNAPSE wordmark, sized by [height]. [onDark] picks the light lettering for dark
/// surfaces (the rail, the brand panel, dark theme); otherwise the dark lettering is used.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({required this.height, required this.onDark, this.semanticLabel, super.key});

  final double height;
  final bool onDark;

  /// Read out instead of the image (for example the product name); null keeps it silent.
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      onDark ? BrandAssets.wordmarkOnDark : BrandAssets.wordmarkOnLight,
      height: height,
      width: height * BrandAssets.wordmarkAspect,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
  }
}

/// The horizontal lockup: symbol then wordmark, in the brand kit proportions (the wordmark's
/// cap height sits at about 40% of the symbol height, with a gap of about a third of it).
class BrandLockup extends StatelessWidget {
  const BrandLockup({required this.height, required this.onDark, this.semanticLabel, super.key});

  /// The symbol height; the wordmark scales from it.
  final double height;
  final bool onDark;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        BrandSymbol(height: height),
        SizedBox(width: height * 0.32),
        BrandWordmark(height: height * 0.40, onDark: onDark, semanticLabel: semanticLabel),
      ],
    );
  }
}
