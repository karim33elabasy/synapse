import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';

/// Interaction states of a control: hovered, focused (keyboard), pressed, disabled.
class PressState {
  const PressState({
    required this.hovered,
    required this.focused,
    required this.pressed,
    required this.enabled,
  });

  final bool hovered;
  final bool focused;
  final bool pressed;
  final bool enabled;
}

/// Gives any child hover, keyboard focus with the 2 px focus ring, press feedback,
/// and Enter/Space activation. Base of every clickable `App*` component.
class AppPressable extends StatefulWidget {
  const AppPressable({
    required this.builder,
    this.onPressed,
    this.radius = AppSizes.rMd,
    this.focusNode,
    this.autofocus = false,
    this.semanticLabel,
    this.showFocusRing = true,
    super.key,
  });

  final Widget Function(BuildContext context, PressState state) builder;
  final VoidCallback? onPressed;
  final double radius;
  final FocusNode? focusNode;
  final bool autofocus;
  final String? semanticLabel;
  final bool showFocusRing;

  @override
  State<AppPressable> createState() => _AppPressableState();
}

class _AppPressableState extends State<AppPressable> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final PressState state = PressState(
      hovered: _hovered,
      focused: _focused,
      pressed: _pressed,
      enabled: _enabled,
    );
    final bool ring =
        _focused &&
        widget.showFocusRing &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel,
      child: FocusableActionDetector(
        enabled: _enabled,
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        mouseCursor: _enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onShowHoverHighlight: (bool v) => setState(() => _hovered = v),
        onShowFocusHighlight: (bool v) => setState(() => _focused = v),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (ActivateIntent _) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: _enabled ? () => setState(() => _pressed = false) : null,
          onTap: widget.onPressed,
          // The 2-px margin keeps the layout of a control the same with and without the ring.
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: AnimatedScale(
              scale: _pressed && _enabled && !AppEffects.reduceMotionOf(context)
                  ? AppMotion.pressScale
                  : 1,
              duration: AppMotion.of(context, AppMotion.instant),
              curve: AppMotion.easeOut,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(widget.radius),
                  boxShadow: ring ? AppShadows.focusRing(c) : null,
                ),
                child: widget.builder(context, state),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
