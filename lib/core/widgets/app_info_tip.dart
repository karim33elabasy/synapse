import 'dart:async';
import 'dart:math' as math;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// The small circled "i" beside a setting. A tap (or hovering, or keyboard focus) opens a small card
/// anchored to it with the setting's name and one to three short sentences: what it does, which
/// choice suits which clinic, and an example. An outside tap, Escape or a second tap closes it.
class AppInfoTip extends StatefulWidget {
  const AppInfoTip({required this.body, this.title, super.key});

  /// The setting's name, shown in bold above the explanation.
  final String? title;

  /// The explanation, already translated.
  final String body;

  /// The widest the card gets; it shrinks on a narrow window.
  static const double cardWidth = 320;

  @override
  State<AppInfoTip> createState() => _AppInfoTipState();
}

class _AppInfoTipState extends State<AppInfoTip> {
  final OverlayPortalController _portal = OverlayPortalController();
  final FocusNode _focus = FocusNode(debugLabel: 'AppInfoTip');

  /// Opened by a tap or the keyboard: stays until closed on purpose.
  bool _pinned = false;
  bool _overIcon = false;
  bool _overCard = false;
  bool _hovered = false;
  bool _focused = false;
  Timer? _hoverTimer;
  ScrollPosition? _scroll;
  Rect _anchor = Rect.zero;
  Size _area = Size.zero;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A scrolled page would leave the card behind its icon: close it instead.
    final ScrollPosition? next = Scrollable.maybeOf(context)?.position;
    if (next != _scroll) {
      _scroll?.removeListener(_onScroll);
      _scroll = next?..addListener(_onScroll);
    }
  }

  void _onScroll() {
    if (!_portal.isShowing) {
      return;
    }
    // A scroll position can also move while the page is being laid out; closing waits for the
    // frame to end then.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _hide();
        }
      });
    } else {
      _hide();
    }
  }

  @override
  void dispose() {
    _hoverTimer?.cancel();
    _scroll?.removeListener(_onScroll);
    HardwareKeyboard.instance.removeHandler(_onKey);
    _focus.dispose();
    super.dispose();
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape &&
        _portal.isShowing) {
      _hide();
      // Handled here, so Escape closes only the card and not the dialog behind it.
      return true;
    }
    return false;
  }

  void _show({required bool pinned}) {
    final RenderBox? box = context.findRenderObject() as RenderBox?;
    final RenderBox? area = Overlay.of(context).context.findRenderObject() as RenderBox?;
    if (box == null || area == null || !box.hasSize) {
      return;
    }
    _anchor = box.localToGlobal(Offset.zero, ancestor: area) & box.size;
    _area = area.size;
    _pinned = _pinned || pinned;
    if (!_portal.isShowing) {
      HardwareKeyboard.instance.addHandler(_onKey);
      _portal.show();
    }
    if (mounted) {
      setState(() {});
    }
  }

  void _hide() {
    _hoverTimer?.cancel();
    _pinned = false;
    if (_portal.isShowing) {
      HardwareKeyboard.instance.removeHandler(_onKey);
      _portal.hide();
      if (mounted) {
        setState(() {});
      }
    }
  }

  void _toggle() => _portal.isShowing && _pinned ? _hide() : _show(pinned: true);

  /// Hover opens after a short pause and closes when the pointer has left both the icon and the card.
  void _hoverChanged() {
    _hoverTimer?.cancel();
    if (_overIcon || _overCard) {
      if (!_portal.isShowing) {
        _hoverTimer = Timer(const Duration(milliseconds: 250), () {
          if (mounted && _overIcon) {
            _show(pinned: false);
          }
        });
      }
      return;
    }
    if (_portal.isShowing && !_pinned) {
      _hoverTimer = Timer(const Duration(milliseconds: 150), () {
        if (mounted && !_overIcon && !_overCard && !_pinned) {
          _hide();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool touch = AppDensity.isTouchOf(context);
    // Small to the eye; on touch the tappable area is the full 48 dp.
    final double side = touch ? AppSizes.s48 : AppSizes.s24;
    final bool open = _portal.isShowing;
    final bool ring =
        _focused && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final String name = widget.title ?? '';
    return Semantics(
      button: true,
      label: name.isEmpty
          ? CommonStrings.infoOpen.tr()
          : CommonStrings.infoAbout.tr(args: <String>[name]),
      // While open, a screen reader reads the explanation itself.
      value: open ? widget.body : null,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (BuildContext overlayContext) => _card(overlayContext),
        child: FocusableActionDetector(
          focusNode: _focus,
          mouseCursor: SystemMouseCursors.click,
          onShowHoverHighlight: (bool v) {
            _overIcon = v;
            setState(() => _hovered = v);
            _hoverChanged();
          },
          onShowFocusHighlight: (bool v) => setState(() => _focused = v),
          onFocusChange: (bool has) {
            final bool keyboard =
                FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
            if (has && keyboard) {
              _show(pinned: false);
            } else if (!has && !_overIcon && !_overCard) {
              _hide();
            }
          },
          shortcuts: const <ShortcutActivator, Intent>{
            SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
            SingleActivator(LogicalKeyboardKey.f1): ActivateIntent(),
          },
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (ActivateIntent _) {
                _toggle();
                return null;
              },
            ),
          },
          child: TapRegion(
            groupId: this,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              child: SizedBox(
                width: side,
                height: side,
                child: Center(
                  child: Container(
                    width: AppSizes.s24,
                    height: AppSizes.s24,
                    decoration: BoxDecoration(
                      color: open || _hovered ? c.primarySoft : AppColors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(color: ring ? c.primary : AppColors.transparent, width: 2),
                    ),
                    child: Icon(
                      AppIcons.info,
                      size: AppSizes.s16,
                      color: open || _hovered ? c.primary : c.textMuted,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _card(BuildContext overlayContext) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String? title = widget.title;
    return Positioned.fill(
      child: CustomSingleChildLayout(
        delegate: _TipLayout(anchor: _anchor, area: _area),
        child: TapRegion(
          groupId: this,
          onTapOutside: (_) => _hide(),
          child: MouseRegion(
            onEnter: (_) {
              _overCard = true;
              _hoverChanged();
            },
            onExit: (_) {
              _overCard = false;
              _hoverChanged();
            },
            // The explanation follows the reading direction of the screen it sits on.
            child: Directionality(
              textDirection: Directionality.of(context),
              child: Container(
                key: const ValueKey<String>('app_info_card'),
                constraints: const BoxConstraints(maxWidth: AppInfoTip.cardWidth),
                padding: const EdgeInsets.all(AppSizes.s12),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(AppSizes.r12),
                  border: Border.all(color: c.border),
                  boxShadow: AppShadows.level2(c),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      if (title != null && title.isNotEmpty) ...<Widget>[
                        Text(title, style: t.bodyStrong.copyWith(color: c.textPrimary)),
                        const SizedBox(height: AppSizes.s4),
                      ],
                      Text(widget.body, style: t.body.copyWith(color: c.textSecondary)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Puts the card under its icon (above when there is no room below) and keeps all of it inside the
/// window, whatever the reading direction.
class _TipLayout extends SingleChildLayoutDelegate {
  const _TipLayout({required this.anchor, required this.area});

  final Rect anchor;
  final Size area;

  static const double _margin = AppSizes.s8;
  static const double _gap = AppSizes.s4;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) => BoxConstraints(
    maxWidth: math.max(0, constraints.maxWidth - 2 * _margin),
    maxHeight: math.max(0, constraints.maxHeight - 2 * _margin),
  );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final double maxX = math.max(_margin, size.width - childSize.width - _margin);
    final double x = (anchor.center.dx - childSize.width / 2).clamp(_margin, maxX);
    final double below = anchor.bottom + _gap;
    final double above = anchor.top - _gap - childSize.height;
    final bool fitsBelow = below + childSize.height <= size.height - _margin;
    final double maxY = math.max(_margin, size.height - childSize.height - _margin);
    final double y = (fitsBelow || above < _margin ? below : above).clamp(_margin, maxY);
    return Offset(x, y);
  }

  @override
  bool shouldRelayout(_TipLayout old) => old.anchor != anchor || old.area != area;
}

/// A label with its info icon right after the text. Used above fields and groups of choices, so every
/// setting shows its explanation in the same place. With [description] the short "what is it used
/// for" line shows under the label.
class AppInfoLabel extends StatelessWidget {
  const AppInfoLabel({
    required this.label,
    this.help,
    this.helpTitle,
    this.style,
    this.description,
    super.key,
  });

  final String label;

  /// The explanation; without it this is a plain label.
  final String? help;

  /// The card's title when it should differ from [label].
  final String? helpTitle;
  final TextStyle? style;

  /// The always-visible line under the label (see [AppDescription]).
  final String? description;

  @override
  Widget build(BuildContext context) {
    final Widget text = Text(
      label,
      style: style ?? context.type.label.copyWith(color: context.colors.textSecondary),
    );
    final String? help = this.help;
    final Widget line = help == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(child: text),
              const SizedBox(width: AppSizes.s4),
              AppInfoTip(title: helpTitle ?? label, body: help),
            ],
          );
    final String? description = this.description;
    if (description == null) {
      return line;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[line, AppDescription(description)],
    );
  }
}
