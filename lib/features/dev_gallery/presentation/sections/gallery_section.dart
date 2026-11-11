import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';

/// A titled block of the gallery.
class GallerySection extends StatelessWidget {
  const GallerySection({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s16),
      child: AppSection(title: title, child: child),
    );
  }
}

/// A caption above one example.
class GalleryExample extends StatelessWidget {
  const GalleryExample({required this.label, required this.child, super.key});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(label, style: context.type.caption.copyWith(color: context.colors.textMuted)),
        const SizedBox(height: AppSizes.s4),
        child,
      ],
    );
  }
}
