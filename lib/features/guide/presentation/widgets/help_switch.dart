import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/guide_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/features/guide/domain/help_state.dart';
import 'package:synapse/features/guide/presentation/manager/help_cubit.dart';

/// "Help: explain each step" (specs/013 US5): turns the explanation lines under every step, field
/// and screen title on or off for the member, on every PC. Shown in My panel and on the desk
/// header ([compact]). Nothing is shown without a [HelpCubit] above it (tests of single screens).
class HelpSwitch extends StatelessWidget {
  const HelpSwitch({this.compact = false, super.key});

  /// The small form for a header: the label in a caption beside the switch.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final HelpCubit? cubit = context.read<HelpCubit?>();
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return BlocBuilder<HelpCubit, HelpState>(
      bloc: cubit,
      buildWhen: (HelpState a, HelpState b) => a.on != b.on,
      builder: (BuildContext context, HelpState s) {
        final String label = GuideStrings.helpTitle.tr();
        return MergeSemantics(
          child: Row(
            mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
            children: <Widget>[
              Flexible(
                fit: compact ? FlexFit.loose : FlexFit.tight,
                child: Text(
                  label,
                  style: (compact ? t.caption : t.body).copyWith(
                    color: compact ? c.textSecondary : c.textPrimary,
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.s8),
              Switch(
                key: const ValueKey<String>('help_switch'),
                value: s.on,
                onChanged: (bool on) => cubit.setHelp(on ? 'on' : 'off'),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The one-time note when automatic Help turns itself off: "Keep it on" turns it back on for good;
/// "OK" (or closing the note) leaves it off. Either way it is not shown again on this PC.
Future<void> showHelpOffNote(BuildContext context, HelpCubit cubit) async {
  final bool? keepOn = await showAppDialog<bool>(
    context,
    builder: (BuildContext ctx) => AppDialog(
      title: GuideStrings.helpTitle.tr(),
      body: Text(GuideStrings.helpOffNote.tr()),
      actions: <Widget>[
        AppButton(
          label: GuideStrings.helpKeepOn.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
        AppButton(
          label: GuideStrings.helpOk.tr(),
          autofocus: true,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
      ],
    ),
  );
  await cubit.noteShown();
  if (keepOn ?? false) {
    await cubit.setHelp('on');
  }
}
