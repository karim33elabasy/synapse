import 'package:flutter/material.dart';
import 'package:synapse/core/widgets/language_picker_button.dart';

/// The language choice on screens that have no top bar.
class LanguageSwitchButton extends StatelessWidget {
  const LanguageSwitchButton({super.key});

  @override
  Widget build(BuildContext context) => const LanguagePickerButton();
}
