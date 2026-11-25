import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/phone_util.dart';

/// A phone number: national form, aligned digits, always left-to-right.
class AppPhoneText extends StatelessWidget {
  const AppPhoneText(this.e164, {this.style, super.key});

  final String e164;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    return Text(
      PhoneUtil.display(e164),
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
      style: t.numeric(style ?? t.body.copyWith(color: context.colors.textPrimary)),
    );
  }
}

/// A patient number, ticket or other code: aligned digits, always left-to-right.
class AppCodeText extends StatelessWidget {
  const AppCodeText(this.code, {this.style, super.key});

  final String code;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    final TextStyle base = style ?? t.body.copyWith(color: context.colors.textSecondary);
    return Text(
      code,
      textDirection: ui.TextDirection.ltr,
      maxLines: 1,
      // Codes are set in the mono face (0 and O differ), at the size and colour asked for.
      style: t.mono.copyWith(
        color: base.color,
        fontSize: base.fontSize,
        fontWeight: base.fontWeight,
      ),
    );
  }
}

/// A date (or date and time) in the app's language.
class AppDateText extends StatelessWidget {
  const AppDateText(this.value, {this.withTime = false, this.hijri = false, this.style, super.key});

  final DateTime value;
  final bool withTime;

  /// Adds the Umm al-Qura date as a second line (clinic rule `PatientRules.hijri`).
  final bool hijri;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final String lang = Localizations.localeOf(context).languageCode;
    final TextStyle s = style ?? context.type.body.copyWith(color: context.colors.textSecondary);
    final Text main = Text(
      withTime ? AppFormat.dateTime(value, lang) : AppFormat.date(value, lang),
      maxLines: 1,
      style: s,
    );
    if (!hijri) {
      return main;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        main,
        Text(
          AppFormat.hijriDate(value, lang),
          maxLines: 1,
          style: s.copyWith(color: context.colors.textMuted),
        ),
      ],
    );
  }
}
