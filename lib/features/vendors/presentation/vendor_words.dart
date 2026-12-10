import 'package:easy_localization/easy_localization.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_statement.dart';

/// Words shared by the vendor screens and the printed statement.
abstract class VendorWords {
  static String kindKey(VendorKind k) => switch (k) {
    VendorKind.lab => VendorStrings.kindLab,
    VendorKind.supplier => VendorStrings.kindSupplier,
    VendorKind.service => VendorStrings.kindService,
    VendorKind.other => VendorStrings.kindOther,
  };

  static String kind(VendorKind k) => kindKey(k).tr();

  static String entryKey(VendorEntryKind k) => switch (k) {
    VendorEntryKind.bill => VendorStrings.lineBill,
    VendorEntryKind.billReversal => VendorStrings.lineBillReversal,
    VendorEntryKind.payment => VendorStrings.linePayment,
    VendorEntryKind.paymentReversal => VendorStrings.linePaymentReversal,
    VendorEntryKind.purchase => VendorStrings.linePurchase,
    VendorEntryKind.purchaseReversal => VendorStrings.linePurchaseReversal,
  };

  /// A `yyyy-MM-dd` day as the clinic writes dates (Western digits).
  static String day(String day) {
    final DateTime? d = DateTime.tryParse(day);
    return d == null ? day : DateInput.format(d);
  }

  /// What the clinic owes in a few words: "We owe 1,200 EGP", "Nothing owed" or "Paid ahead 300 EGP".
  static String owed(int owedMinor, CurrencyCode cur) {
    if (owedMinor > 0) {
      return VendorStrings.rowOwed.tr(args: <String>[ExpenseLabels.money(owedMinor, cur)]);
    }
    if (owedMinor < 0) {
      return VendorStrings.rowAhead.tr(args: <String>[ExpenseLabels.money(-owedMinor, cur)]);
    }
    return VendorStrings.rowClear.tr();
  }

  /// A statement line's second line: the reference, the account it was paid from and the note.
  static String detail(VendorEntry e) => <String>[
    if ((e.reference ?? '').trim().isNotEmpty) e.reference!.trim(),
    if (e.accountName.isNotEmpty)
      VendorStrings.lineFrom.tr(
        args: <String>[
          e.accountName.startsWith(VendorPayment.kindMarker)
              ? ExpenseLabels.kind(e.accountName.substring(VendorPayment.kindMarker.length))
              : e.accountName,
        ],
      ),
    if ((e.note ?? '').trim().isNotEmpty) e.note!.trim(),
  ].join(' · ');
}
