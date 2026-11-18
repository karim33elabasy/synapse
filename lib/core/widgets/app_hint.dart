import 'package:flutter/material.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// "What is this?" beside a label: the info icon with a short plain-language explanation.
/// Kept for the fields that pass only a message; new code gives [AppInfoTip] a title too.
class AppHint extends StatelessWidget {
  const AppHint(this.message, {this.title, super.key});

  final String message;
  final String? title;

  @override
  Widget build(BuildContext context) => AppInfoTip(title: title, body: message);
}
