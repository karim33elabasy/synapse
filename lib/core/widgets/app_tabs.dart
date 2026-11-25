import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_pressable.dart';

class AppTab<T> {
  const AppTab({required this.value, required this.label});

  final T value;
  final String label;
}

/// Horizontal tabs with a 2-px underline in the accent colour. Left and right arrows move between
/// them (swapped in Arabic); Enter and Space choose the focused tab.
class AppTabs<T> extends StatelessWidget {
  const AppTabs({required this.tabs, required this.value, required this.onChanged, super.key});

  final List<AppTab<T>> tabs;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    return Focus(
      onKeyEvent: (FocusNode node, KeyEvent event) {
        if (event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        final int index = tabs.indexWhere((AppTab<T> t) => t.value == value);
        final bool forward = event.logicalKey == LogicalKeyboardKey.arrowRight;
        final bool back = event.logicalKey == LogicalKeyboardKey.arrowLeft;
        if (!forward && !back) {
          return KeyEventResult.ignored;
        }
        final bool moveNext = rtl ? back : forward;
        final int next = moveNext ? index + 1 : index - 1;
        if (next < 0 || next >= tabs.length) {
          return KeyEventResult.handled;
        }
        onChanged(tabs[next].value);
        return KeyEventResult.handled;
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final AppTab<T> tab in tabs)
            AppPressable(
              key: ValueKey<String>('tab_${tab.label}'),
              semanticLabel: tab.label,
              onPressed: () => onChanged(tab.value),
              builder: (BuildContext context, PressState s) {
                final bool selected = tab.value == value;
                return Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSizes.s12,
                    vertical: AppSizes.s8,
                  ),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: selected ? c.accent : AppColors.transparent,
                        width: 2,
                      ),
                    ),
                    // A soft glow under the underline, only while the tab has the keyboard.
                    boxShadow: selected && s.focused
                        ? <BoxShadow>[
                            BoxShadow(
                              color: c.focusHalo,
                              blurRadius: AppSizes.s12,
                              offset: const Offset(0, AppSizes.s4),
                              spreadRadius: -AppSizes.s4,
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    tab.label,
                    style: context.type.bodyStrong.copyWith(
                      color: selected ? c.primary : (s.hovered ? c.textPrimary : c.textSecondary),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
