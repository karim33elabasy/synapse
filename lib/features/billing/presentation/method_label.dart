import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';

/// The words of a payment method: the owner's own name in the screen's language, or the starting
/// method's glossary text.
String methodLabel(PaymentMethodEntity m, String languageCode) {
  final String? own = m.nameFor(languageCode);
  if (own != null) {
    return own;
  }
  switch (m.code) {
    case 'cash':
      return BillingStrings.methodCash.tr();
    case 'card':
      return BillingStrings.methodCard.tr();
    case 'instapay':
      return BillingStrings.methodInstapay.tr();
    case 'wallet':
      return BillingStrings.methodWallet.tr();
    default:
      return m.nameEn.isNotEmpty ? m.nameEn : m.nameAr;
  }
}
