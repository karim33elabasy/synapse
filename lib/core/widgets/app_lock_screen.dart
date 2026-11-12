import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';

/// The full-window frame of every screen shown while nobody is working: sign-in, set-up and
/// the lock screen. It is opaque: nothing of the app underneath shows through (privacy:
/// content is hidden, not blurred). [heading] is the product or the clinic name; [topEnd]
/// holds the language switch.
class AppLockScreen extends StatelessWidget {
  const AppLockScreen({
    required this.heading,
    required this.title,
    required this.child,
    this.intro,
    this.topEnd,
    super.key,
  });

  final String heading;
  final String title;
  final String? intro;
  final Widget child;
  final Widget? topEnd;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Material(
      color: c.canvas,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            if (topEnd != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: Padding(padding: const EdgeInsets.all(AppSizes.s16), child: topEnd),
              )
            else
              const SizedBox(height: AppSizes.s16 + AppSizes.s40),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(AppSizes.s24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: AppSizes.sheetNarrow),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          heading,
                          textAlign: TextAlign.center,
                          style: context.type.display.copyWith(color: c.primary),
                        ),
                        const SizedBox(height: AppSizes.s24),
                        AppCard(
                          padding: const EdgeInsets.all(AppSizes.s24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Text(
                                title,
                                style: context.type.headline.copyWith(color: c.textPrimary),
                              ),
                              if (intro != null) ...<Widget>[
                                const SizedBox(height: AppSizes.s4),
                                Text(
                                  intro!,
                                  style: context.type.body.copyWith(color: c.textSecondary),
                                ),
                              ],
                              const SizedBox(height: AppSizes.s20),
                              child,
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
