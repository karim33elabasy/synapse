import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/basis_points.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// How a service's lab or material cost is known (specs/015 R5): none, a fixed amount per unit, or
/// a percent of the price. Stored as `cost_kind` / `cost_value` (minor units or basis points).
typedef ItemCost = ({String kind, int value});

/// "Lab or material cost" in the service editor (T022). A doctor whose plan takes the lab off
/// before the percent has this taken off each line of the service.
class ItemCostField extends StatefulWidget {
  const ItemCostField({
    required this.initial,
    required this.currency,
    required this.onChanged,
    super.key,
  });

  final ItemCost initial;
  final CurrencyCode currency;
  final ValueChanged<ItemCost> onChanged;

  @override
  State<ItemCostField> createState() => _ItemCostFieldState();
}

class _ItemCostFieldState extends State<ItemCostField> {
  late String _kind = widget.initial.kind;
  late int _fixed = widget.initial.kind == 'fixed' ? widget.initial.value : 0;
  late final TextEditingController _percent = TextEditingController(
    text: widget.initial.kind == 'percent' ? BasisPoints.format(widget.initial.value) : '',
  );

  @override
  void dispose() {
    _percent.dispose();
    super.dispose();
  }

  void _send() => widget.onChanged((
    kind: _kind,
    value: switch (_kind) {
      'fixed' => _fixed,
      'percent' => BasisPoints.parse(_percent.text) ?? 0,
      _ => 0,
    },
  ));

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey<String>('service_cost'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppSegmented<String>(
          label: DoctorPayStrings.costLabel.tr(),
          help: DoctorPayStrings.costHelp.tr(),
          segments: <AppSegment<String>>[
            AppSegment<String>(value: 'none', label: DoctorPayStrings.costNone.tr()),
            AppSegment<String>(value: 'fixed', label: DoctorPayStrings.costFixed.tr()),
            AppSegment<String>(value: 'percent', label: DoctorPayStrings.costPercent.tr()),
          ],
          value: _kind,
          onChanged: (String v) {
            setState(() => _kind = v);
            _send();
          },
        ),
        if (_kind == 'fixed')
          AppMoneyField(
            key: const ValueKey<String>('service_cost_amount'),
            currency: widget.currency,
            initial: Money(_fixed, widget.currency),
            label: DoctorPayStrings.costAmount.tr(),
            help: DoctorPayStrings.costAmountHelp.tr(),
            onChanged: (Money? m) {
              _fixed = m?.minor ?? 0;
              _send();
            },
          ),
        if (_kind == 'percent')
          AppTextField(
            key: const ValueKey<String>('service_cost_percent'),
            controller: _percent,
            kind: AppTextFieldKind.text,
            label: DoctorPayStrings.costPercentField.tr(),
            help: DoctorPayStrings.costPercentHelp.tr(),
            errorText: _percent.text.trim().isNotEmpty && BasisPoints.parse(_percent.text) == null
                ? DoctorPayStrings.errPercent.tr()
                : null,
            ltr: true,
            onChanged: (_) {
              setState(() {});
              _send();
            },
          ),
      ],
    );
  }
}
