import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';

/// "Owed to vendors" on the owner's month page: what the clinic still owes labs and suppliers now, with
/// a way to the vendors list. [owedMinor] streams the total (only what is owed; advances are not netted).
class VendorPayablesCard extends StatelessWidget {
  const VendorPayablesCard({
    required this.owedMinor,
    required this.currency,
    required this.onOpen,
    super.key,
  });

  final Stream<int> owedMinor;
  final CurrencyCode currency;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => StreamBuilder<int>(
    stream: owedMinor,
    builder: (BuildContext context, AsyncSnapshot<int> s) => AppKpiTile(
      key: const ValueKey<String>('month_payables'),
      label: VendorStrings.monthPayables.tr(),
      value: ExpenseLabels.money(s.data ?? 0, currency),
      help: VendorStrings.monthPayablesHelp.tr(),
      loading: !s.hasData,
      footer: AppButton(
        key: const ValueKey<String>('month_payables_open'),
        label: VendorStrings.open.tr(),
        variant: AppButtonVariant.ghost,
        onPressed: onOpen,
      ),
    ),
  );
}
