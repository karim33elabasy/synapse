import 'dart:ui' as ui;

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/money_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';

/// An amount with its currency symbol. Digits stay left to right in both languages.
class AppMoney extends StatelessWidget {
  const AppMoney(this.money, {this.style, super.key});

  final Money money;

  /// Defaults to the numeric body style.
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final String? symbolKey = MoneyStrings.symbolKey(money.currency.code);
    final String symbol = symbolKey == null ? money.currency.code : symbolKey.tr();
    final TextStyle base = style ?? context.type.numeric(context.type.body);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(MoneyFormat.amount(money), textDirection: ui.TextDirection.ltr, style: base),
        const SizedBox(width: AppSizes.s4),
        Text(symbol, style: base),
      ],
    );
  }
}
