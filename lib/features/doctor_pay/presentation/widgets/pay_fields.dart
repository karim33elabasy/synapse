import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/utils/basis_points.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// A percent typed as text and given back in basis points (null when it is not a percent).
class PercentField extends StatefulWidget {
  const PercentField({
    required this.initialBp,
    required this.label,
    required this.help,
    required this.onChanged,
    this.maxBp = 10000,
    this.enabled = true,
    super.key,
  });

  final int initialBp;
  final String label;
  final String help;
  final ValueChanged<int?> onChanged;
  final int maxBp;
  final bool enabled;

  @override
  State<PercentField> createState() => _PercentFieldState();
}

class _PercentFieldState extends State<PercentField> {
  late final TextEditingController _c = TextEditingController(
    text: BasisPoints.format(widget.initialBp),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bool bad = BasisPoints.parse(_c.text, maxBp: widget.maxBp) == null;
    return AppTextField(
      controller: _c,
      // Text, not number: a percent may have a decimal point (12.5).
      kind: AppTextFieldKind.text,
      label: widget.label,
      help: widget.help,
      enabled: widget.enabled,
      ltr: true,
      errorText: bad ? DoctorPayStrings.errPercent.tr() : null,
      onChanged: (String v) {
        setState(() {});
        widget.onChanged(BasisPoints.parse(v, maxBp: widget.maxBp));
      },
    );
  }
}

/// An amount in minor units (0 when empty).
class AmountField extends StatelessWidget {
  const AmountField({
    required this.initialMinor,
    required this.currency,
    required this.label,
    required this.help,
    required this.onChanged,
    this.enabled = true,
    super.key,
  });

  final int initialMinor;
  final CurrencyCode currency;
  final String label;
  final String help;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) => AppMoneyField(
    currency: currency,
    initial: Money(initialMinor, currency),
    label: label,
    help: help,
    enabled: enabled,
    onChanged: (Money? m) => onChanged(m?.minor ?? 0),
  );
}

/// A whole number from [min] to [max]; empty gives null (e.g. the month's pay day: empty = last day).
class PayDayField extends StatefulWidget {
  const PayDayField({
    required this.initial,
    required this.label,
    required this.onChanged,
    this.help,
    this.min = 1,
    this.max = 28,
    this.enabled = true,
    super.key,
  });

  final int? initial;
  final String label;
  final ValueChanged<int?> onChanged;
  final String? help;
  final int min;
  final int max;
  final bool enabled;

  @override
  State<PayDayField> createState() => _PayDayFieldState();
}

class _PayDayFieldState extends State<PayDayField> {
  late final TextEditingController _c = TextEditingController(
    text: widget.initial == null ? '' : '${widget.initial}',
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: _c,
    kind: AppTextFieldKind.number,
    label: widget.label,
    help: widget.help ?? widget.label,
    enabled: widget.enabled,
    ltr: true,
    onChanged: (String v) {
      final int? n = int.tryParse(v.trim());
      widget.onChanged(n?.clamp(widget.min, widget.max));
    },
  );
}
