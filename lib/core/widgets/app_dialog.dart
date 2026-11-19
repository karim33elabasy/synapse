import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_shadows.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';

/// A confirm dialog. Returns true when confirmed. The confirm button is focused, so
/// Enter confirms and Esc cancels.
Future<bool> showAppConfirm(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  required String cancelLabel,
  String? body,
  bool danger = false,
}) async {
  final bool? result = await showDialog<bool>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (BuildContext context) {
      return AppDialog(
        title: title,
        body: body == null ? null : Text(body),
        actions: <Widget>[
          AppButton(
            label: cancelLabel,
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(context).pop(false),
          ),
          AppButton(
            label: confirmLabel,
            variant: danger ? AppButtonVariant.danger : AppButtonVariant.primary,
            autofocus: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      );
    },
  );
  return result ?? false;
}

/// Opens [builder] (usually an [AppDialog]) over the screen with the app's scrim; returns what the
/// dialog pops.
Future<T?> showAppDialog<T>(BuildContext context, {required WidgetBuilder builder}) =>
    showDialog<T>(context: context, barrierColor: context.colors.scrim, builder: builder);

class AppDialog extends StatelessWidget {
  const AppDialog({required this.title, this.body, this.actions = const <Widget>[], super.key});

  final String title;
  final Widget? body;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.dialogMax),
        child: Padding(
          padding: const EdgeInsets.all(AppSizes.s24),
          child: Material(
            color: AppColors.transparent,
            child: Container(
              padding: const EdgeInsets.all(AppSizes.s24),
              decoration: BoxDecoration(
                color: c.surfaceRaised,
                borderRadius: BorderRadius.circular(AppSizes.r16),
                border: Border.all(color: c.border),
                boxShadow: AppShadows.level3(c),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(title, style: context.type.title.copyWith(color: c.textPrimary)),
                  if (body != null) ...<Widget>[
                    const SizedBox(height: AppSizes.s8),
                    // A tall body (e.g. the cash count) scrolls instead of overflowing on a short window.
                    Flexible(
                      child: SingleChildScrollView(
                        child: DefaultTextStyle.merge(
                          style: context.type.body.copyWith(color: c.textSecondary),
                          child: body!,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: AppSizes.s24),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: AppSizes.s8,
                      runSpacing: AppSizes.s8,
                      children: actions,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
