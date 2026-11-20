import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';

/// One state line on a page: a tick when done, an info mark otherwise.
class SetupLine {
  const SetupLine({required this.done, required this.text});

  final bool done;
  final String text;
}

/// A page that is filled in on another screen: what is there now, and one button that opens it.
/// The screen brings the owner back to the guide (the bar above every screen).
class SetupOpenBody extends StatelessWidget {
  const SetupOpenBody({
    required this.lines,
    required this.buttonKey,
    required this.buttonLabel,
    required this.primary,
    required this.onOpen,
    super.key,
  });

  final List<SetupLine> lines;
  final String buttonKey;
  final String buttonLabel;

  /// The filled button while the page still needs the owner; an outline once it is done.
  final bool primary;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s12,
      children: <Widget>[
        for (final SetupLine l in lines) SetupStateLine(done: l.done, text: l.text),
        AppButton(
          key: ValueKey<String>(buttonKey),
          label: buttonLabel,
          variant: primary ? AppButtonVariant.soft : AppButtonVariant.secondary,
          onPressed: onOpen,
        ),
        Text(
          SetupStrings.wizOpensScreen.tr(),
          style: context.type.caption.copyWith(color: c.textMuted),
        ),
      ],
    );
  }
}

class SetupStateLine extends StatelessWidget {
  const SetupStateLine({required this.done, required this.text, super.key});

  final bool done;
  final String text;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Row(
      spacing: AppSizes.s8,
      children: <Widget>[
        Icon(
          done ? AppIcons.checkCircle : AppIcons.info,
          size: AppSizes.iconDesktop,
          color: done ? c.success : c.textMuted,
        ),
        Expanded(
          child: Text(text, style: context.type.body.copyWith(color: c.textPrimary)),
        ),
      ],
    );
  }
}
