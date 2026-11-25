import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/effects/app_effects.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// Opens a sheet from the end side, so the list stays visible behind it.
/// Esc, the close button and a click outside all call the sheet's `onCloseRequested`.
Future<T?> showAppSideSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double width = AppSizes.sheetNarrow,
}) {
  final AppColors c = context.colors;
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: c.scrim,
    transitionDuration: AppMotion.fade(context, AppMotion.gentle),
    pageBuilder: (BuildContext context, _, _) {
      return Align(
        alignment: AlignmentDirectional.centerEnd,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: width),
          child: builder(context),
        ),
      );
    },
    transitionBuilder: (BuildContext context, Animation<double> a, _, Widget child) {
      // "Reduce motion": a fade only, no slide.
      if (AppEffects.reduceMotionOf(context)) {
        return FadeTransition(opacity: a, child: child);
      }
      final bool rtl = Directionality.of(context) == ui.TextDirection.rtl;
      final Animation<Offset> slide = Tween<Offset>(
        begin: Offset(rtl ? -1 : 1, 0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: a, curve: AppMotion.sheet));
      return SlideTransition(position: slide, child: child);
    },
  );
}

/// The sheet's frame: title, scrolling body, fixed footer.
class AppSideSheet extends StatelessWidget {
  const AppSideSheet({
    required this.title,
    required this.child,
    required this.onCloseRequested,
    required this.closeTooltip,
    this.footer,
    super.key,
  });

  final String title;
  final Widget child;
  final Widget? footer;
  final String closeTooltip;

  /// Called for Esc, the close button and a click outside. The owner decides whether
  /// to ask first (something was typed) and then pops.
  final VoidCallback onCloseRequested;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, _) {
        if (!didPop) {
          onCloseRequested();
        }
      },
      // The frame is a glass overlay (header and footer); the body, which holds a form or a list,
      // is solid (FR-014).
      child: AppGlass(
        kind: GlassKind.overlay,
        radius: BorderRadius.zero,
        child: Material(
          color: AppColors.transparent,
          child: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    AppSizes.s24,
                    AppSizes.s16,
                    AppSizes.s12,
                    AppSizes.s12,
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          title,
                          style: context.type.title.copyWith(color: c.textPrimary),
                        ),
                      ),
                      AppIconButton(
                        icon: AppIcons.close,
                        tooltip: closeTooltip,
                        onPressed: onCloseRequested,
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: c.border),
                Expanded(
                  child: ColoredBox(
                    color: c.surface,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(AppSizes.s24),
                      child: child,
                    ),
                  ),
                ),
                if (footer != null) ...<Widget>[
                  Divider(height: 1, color: c.border),
                  Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: AppSizes.s24,
                      vertical: AppSizes.s16,
                    ),
                    child: footer,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
