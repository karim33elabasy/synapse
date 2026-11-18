import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_typography.dart';

/// The short line that is always shown under a setting's name: in a few plain words, what the
/// setting is used for or where it takes effect ("Shown on the printed receipt."). Muted caption,
/// wraps to two lines at most. The longer explanation stays behind the info icon ([help:]).
///
/// Every shared field takes it through `description:` (`AppTextField`, `AppMoneyField`,
/// `AppPasswordField`, `AppSelect`, `AppSegmented`, `AppCheckbox`, `AppTimeField`, `AppDateField`,
/// `AppSection`, `AppInfoLabel`, `AppListTile`).
class AppDescription extends StatelessWidget {
  const AppDescription(this.text, {super.key});

  final String text;

  /// A description longer than this wraps; past two lines it is cut with an ellipsis.
  static const int maxLines = 2;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 2),
      child: Text(
        text,
        maxLines: maxLines,
        overflow: TextOverflow.ellipsis,
        style: context.type.caption.copyWith(color: context.colors.textMuted),
      ),
    );
  }
}
