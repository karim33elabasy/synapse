import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

/// Initials on a tint derived from the name, so the same person always has the same colour.
class AppAvatar extends StatelessWidget {
  const AppAvatar({required this.name, this.size = 36, super.key});

  final String name;
  final double size;

  String get _initials {
    final List<String> parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((String p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) {
      return '?';
    }
    final String first = String.fromCharCode(parts.first.runes.first);
    if (parts.length == 1) {
      return first.toUpperCase();
    }
    // Arabic gets one letter: two isolated letters ("ع ع") read like digits ("٤٤") at avatar size.
    if (RegExp(r'[\u0600-\u06FF]').hasMatch(first)) {
      return first;
    }
    return '$first ${String.fromCharCode(parts.last.runes.first)}'.toUpperCase();
  }

  bool get _isArabic => RegExp(r'[\u0600-\u06FF]').hasMatch(_initials);

  @override
  Widget build(BuildContext context) {
    final Color hue =
        AppColors.departmentHues[name.hashCode.abs() % AppColors.departmentHues.length];
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: hue.withValues(alpha: dark ? 0.28 : 0.14),
        shape: BoxShape.circle,
      ),
      child: Text(
        _initials,
        style: context.type.label
            .copyWith(
              color: dark ? context.colors.textPrimary : hue,
              fontSize: size * (_isArabic ? 0.44 : 0.36),
              fontWeight: FontWeight.w600,
            )
            // Arabic initials use IBM Plex Sans Arabic, whose letter shapes stay distinct when small.
            .copyWith(
              fontFamily: _isArabic ? 'IBMPlexSansArabic' : null,
              fontFamilyFallback: _isArabic ? const <String>['NotoKufiArabic'] : null,
            ),
      ),
    );
  }
}

/// A row for a person or item in a list: leading, title, subtitle, trailing action.
class AppListTile extends StatelessWidget {
  const AppListTile({
    required this.title,
    this.subtitle,
    this.description,
    this.leading,
    this.trailing,
    this.onPressed,
    this.selected = false,
    super.key,
  });

  final String title;
  final Widget? subtitle;

  /// A short muted line under the title (see [AppDescription]); for a settings entry, what is inside.
  final String? description;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    Widget content(bool hovered) {
      return Container(
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s12,
          vertical: AppSizes.s8,
        ),
        decoration: BoxDecoration(
          color: selected
              ? c.primarySoft
              : (hovered ? c.primarySoft.withValues(alpha: 0.5) : AppColors.transparent),
          borderRadius: BorderRadius.circular(AppSizes.rMd),
        ),
        child: Row(
          children: <Widget>[
            if (leading != null) ...<Widget>[leading!, const SizedBox(width: AppSizes.s12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                  ?subtitle,
                  if (description != null) AppDescription(description!),
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[const SizedBox(width: AppSizes.s8), trailing!],
          ],
        ),
      );
    }

    if (onPressed == null) {
      return content(false);
    }
    return AppPressable(
      onPressed: onPressed,
      semanticLabel: title,
      builder: (BuildContext context, PressState s) => content(s.hovered),
    );
  }
}
