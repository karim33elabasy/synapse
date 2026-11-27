import 'package:flutter/material.dart';
import 'package:synapse/core/widgets/app_lock_screen.dart';
import 'package:synapse/features/sign_in/presentation/widgets/language_switch_button.dart';

/// The frame of every screen a PC shows before it belongs to a clinic: the product name,
/// one card, and the language switch. No rail, no patients.
class WelcomeFrame extends StatelessWidget {
  const WelcomeFrame({required this.title, required this.child, this.intro, super.key});

  final String title;
  final String? intro;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AppLockScreen(
      heading: BrandConstants.productName,
      brand: const ProductBrand(),
      title: title,
      intro: intro,
      topEnd: const LanguageSwitchButton(),
      child: child,
    );
  }
}
