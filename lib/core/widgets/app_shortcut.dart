import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// A small key hint ("F2", "Ctrl K", "Enter") shown beside the action it triggers.
/// Keys read the same in both languages and are always left-to-right.
class AppShortcut extends StatelessWidget {
  const AppShortcut(this.keys, {super.key});

  final String keys;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: AppSizes.s8,
        vertical: AppSizes.s2,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.r6),
        border: Border.all(color: c.border),
      ),
      child: Text(
        keys,
        textDirection: ui.TextDirection.ltr,
        style: context.type
            .numeric(context.type.caption)
            .copyWith(color: c.textMuted),
      ),
    );
  }
}
