import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Short feedback at the bottom start corner. Stays 4 seconds (or [show]'s `duration`), never covers the
/// primary action, and can carry one action ("Open", "Undo").
abstract class AppToast {
  static OverlayEntry? _current;

  static void show(
    BuildContext context, {
    required String message,
    AppTone tone = AppTone.success,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(seconds: 4),
  }) {
    _current?.remove();
    _current = null;
    final OverlayState overlay = Overlay.of(context, rootOverlay: true);
    late final OverlayEntry entry;
    void close() {
      if (_current == entry) {
        _current = null;
      }
      if (entry.mounted) {
        entry.remove();
      }
    }

    entry = OverlayEntry(
      builder: (BuildContext context) => _ToastView(
        message: message,
        tone: tone,
        duration: duration,
        actionLabel: actionLabel,
        onAction: onAction == null
            ? null
            : () {
                close();
                onAction();
              },
        onDone: close,
      ),
    );
    _current = entry;
    overlay.insert(entry);
  }
}

class _ToastView extends StatefulWidget {
  const _ToastView({
    required this.message,
    required this.tone,
    required this.onDone,
    this.duration = const Duration(seconds: 4),
    this.actionLabel,
    this.onAction,
  });

  /// How long it stays (an Undo of a money row stays longer, specs/014).
  final Duration duration;
  final String message;
  final AppTone tone;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDone;

  @override
  State<_ToastView> createState() => _ToastViewState();
}

class _ToastViewState extends State<_ToastView> with SingleTickerProviderStateMixin {
  // The controller is the toast's lifetime: fade in, stay, fade out.
  late final AnimationController _life = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..forward().whenComplete(widget.onDone);

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  IconData get _icon {
    switch (widget.tone) {
      case AppTone.success:
        return AppIcons.checkCircle;
      case AppTone.warning:
        return AppIcons.warning;
      case AppTone.danger:
        return AppIcons.error;
      case AppTone.neutral:
      case AppTone.info:
      case AppTone.primary:
        return AppIcons.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final ({Color fg, Color bg}) tc = toneColors(c, widget.tone);
    final Animation<double> opacity = TweenSequence<double>(<TweenSequenceItem<double>>[
      TweenSequenceItem<double>(tween: Tween<double>(begin: 0, end: 1), weight: 5),
      TweenSequenceItem<double>(tween: ConstantTween<double>(1), weight: 90),
      TweenSequenceItem<double>(tween: Tween<double>(begin: 1, end: 0), weight: 5),
    ]).animate(_life);
    return PositionedDirectional(
      start: AppSizes.s24,
      bottom: AppSizes.s24,
      child: FadeTransition(
        opacity: opacity,
        child: Material(
          color: AppColors.transparent,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 440),
            padding: const EdgeInsetsDirectional.fromSTEB(
              AppSizes.s16,
              AppSizes.s8,
              AppSizes.s8,
              AppSizes.s8,
            ),
            decoration: BoxDecoration(
              color: c.surfaceRaised,
              borderRadius: BorderRadius.circular(AppSizes.r12),
              border: Border.all(color: c.border),
              boxShadow: AppShadows.level2(c),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(_icon, size: 20, color: tc.fg),
                const SizedBox(width: AppSizes.s12),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
                    child: Text(
                      widget.message,
                      style: context.type.body.copyWith(color: c.textPrimary),
                    ),
                  ),
                ),
                if (widget.actionLabel != null) ...<Widget>[
                  const SizedBox(width: AppSizes.s8),
                  AppButton(
                    label: widget.actionLabel!,
                    variant: AppButtonVariant.ghost,
                    onPressed: widget.onAction,
                  ),
                ] else
                  const SizedBox(width: AppSizes.s8),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
