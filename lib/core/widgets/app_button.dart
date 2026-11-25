import 'package:flutter/material.dart';
import 'package:synapse/core/help/help_mode.dart';
import 'package:synapse/core/settings/domain/effects_setting.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_gradients.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

enum AppButtonVariant { primary, secondary, soft, ghost, danger }

enum AppButtonSize { md, lg }

/// The button. One primary per view (docs/DESIGN_SYSTEM.md section 6).
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.md,
    this.icon,
    this.isLoading = false,
    this.shortcutHint,
    this.expand = false,
    this.autofocus = false,
    this.focusNode,
    this.help,
    this.disabledReason,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;

  /// Keeps the width and shows a spinner in place of the icon.
  final bool isLoading;

  /// Key hint shown after the label, for example "F2".
  final String? shortcutHint;
  final bool expand;
  final bool autofocus;
  final FocusNode? focusNode;

  /// What the button does, in plain words: its tooltip, and a caption under it while Help is on.
  final String? help;

  /// Why the button cannot be pressed now ("Add the phone number to save"): a caption under the
  /// disabled button, and its tooltip. Ignored while the button can be pressed.
  final String? disabledReason;

  /// The widest a caption under the button gets.
  static const double captionWidth = 320;

  @override
  Widget build(BuildContext context) {
    if (help == null && disabledReason == null) {
      return _button(context);
    }
    return HelpModeBuilder(builder: _explained);
  }

  /// The button with its tooltip and caption (specs/013 R7, R8).
  Widget _explained(BuildContext context, bool helpOn) {
    final String? reason = onPressed == null && !isLoading ? disabledReason : null;
    final String? tip = reason ?? help;
    final String? caption = reason ?? (helpOn ? help : null);
    Widget child = _button(context);
    if (tip != null) {
      child = Tooltip(message: tip, child: child);
    }
    if (caption == null) {
      return child;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: expand ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
      children: <Widget>[
        child,
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: captionWidth),
          child: Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s4),
            child: Text(
              caption,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: context.type.caption.copyWith(
                color: reason != null ? context.colors.textSecondary : context.colors.textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _button(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool enabled = onPressed != null && !isLoading;
    final double height = size == AppButtonSize.lg
        ? AppSizes.controlTouch
        : AppDensity.controlHeight(context);

    return AppPressable(
      onPressed: enabled ? onPressed : null,
      autofocus: autofocus,
      focusNode: focusNode,
      semanticLabel: label,
      builder: (BuildContext context, PressState s) {
        final _Tones tones = _tones(c, s, onPressed != null);
        final Widget leading = isLoading
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: tones.fg),
              )
            : (icon == null
                  ? const SizedBox.shrink()
                  : Icon(icon, size: AppDensity.iconSize(context), color: tones.fg));
        final bool hasLeading = isLoading || icon != null;
        // Primary: the gradient, an inner top line and the glow (the glow is not painted at Off).
        final bool primary = variant == AppButtonVariant.primary && onPressed != null;
        final bool glow = primary && AppEffects.of(context).level != EffectsLevel.off;
        return AnimatedContainer(
          duration: AppMotion.of(context, AppMotion.instant),
          height: height,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s16),
          foregroundDecoration: primary
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSizes.rMd),
                  border: Border(top: AppShadows.topHighlight(c)),
                )
              : null,
          decoration: BoxDecoration(
            color: primary ? null : tones.bg,
            gradient: primary
                ? (s.pressed
                      ? LinearGradient(colors: <Color>[c.primaryPressed, c.primaryPressed])
                      : AppGradients.primary(c, hover: s.hovered))
                : null,
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            border: Border.all(color: tones.border),
            boxShadow: glow && !s.pressed ? AppShadows.glow(c) : null,
          ),
          child: Row(
            mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (hasLeading) ...<Widget>[leading, const SizedBox(width: AppSizes.s8)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: (size == AppButtonSize.lg ? t.subtitle : t.label).copyWith(
                    color: tones.fg,
                  ),
                ),
              ),
              if (shortcutHint != null) ...<Widget>[
                const SizedBox(width: AppSizes.s8),
                Text(
                  shortcutHint!,
                  style: t.numeric(t.caption).copyWith(color: tones.fg.withValues(alpha: 0.75)),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  _Tones _tones(AppColors c, PressState s, bool notDisabled) {
    const Color none = AppColors.transparent;
    if (!notDisabled) {
      return _Tones(
        c.surfaceSunken,
        c.textMuted,
        variant == AppButtonVariant.secondary ? c.border : none,
      );
    }
    switch (variant) {
      case AppButtonVariant.primary:
        return _Tones(
          s.pressed ? c.primaryPressed : (s.hovered ? c.primaryHover : c.primary),
          c.onPrimary,
          none,
        );
      case AppButtonVariant.danger:
        return _Tones(
          c.danger.withValues(alpha: s.pressed ? 0.8 : (s.hovered ? 0.9 : 1)),
          c.onPrimary,
          none,
        );
      case AppButtonVariant.secondary:
        return _Tones(
          s.pressed ? c.surfaceSunken : (s.hovered ? c.surfaceSunken.withValues(alpha: 0.6) : none),
          c.textPrimary,
          c.borderControl,
        );
      case AppButtonVariant.soft:
        return _Tones(
          c.primarySoft.withValues(alpha: s.hovered || s.pressed ? 0.75 : 1),
          c.primary,
          none,
        );
      case AppButtonVariant.ghost:
        return _Tones(s.pressed || s.hovered ? c.surfaceSunken : none, c.textPrimary, none);
    }
  }
}

class _Tones {
  const _Tones(this.bg, this.fg, this.border);
  final Color bg;
  final Color fg;
  final Color border;
}
