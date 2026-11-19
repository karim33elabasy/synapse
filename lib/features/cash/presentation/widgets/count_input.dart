import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/denominations.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// What a count gives back: the total and, when the notes-and-coins helper was used, the pieces per
/// denomination (specs/006 research R4).
class CountValue {
  const CountValue({required this.totalMinor, this.counts = const <int, int>{}});

  final int totalMinor;
  final Map<int, int> counts;
}

/// The drawer count: a notes-and-coins grid (rows "note x pieces = subtotal" and a running total) or, when
/// the helper is off or the person prefers it, a single amount field. Blind: it never shows what is expected.
class CountInput extends StatefulWidget {
  const CountInput({
    required this.currency,
    required this.onChanged,
    this.helper = true,
    this.hidden = const <int>[],
    this.autofocus = true,
    super.key,
  });

  final CurrencyCode currency;
  final ValueChanged<CountValue?> onChanged;

  /// The clinic's setting "count with notes and coins".
  final bool helper;
  final List<int> hidden;
  final bool autofocus;

  @override
  State<CountInput> createState() => _CountInputState();
}

class _CountInputState extends State<CountInput> {
  late bool _grid = widget.helper;
  final Map<int, int> _counts = <int, int>{};
  int _typed = 0;

  String _fmt(int minor) => MoneyFormat.amount(Money(minor, widget.currency));

  int get _total => _grid ? Denominations.total(_counts) : _typed;

  void _emit() => widget.onChanged(
    CountValue(totalMinor: _total, counts: _grid ? Map<int, int>.of(_counts) : const <int, int>{}),
  );

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<int> notes = Denominations.forCurrency(
      widget.currency.code,
      hidden: widget.hidden.toSet(),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        if (_grid)
          for (int i = 0; i < notes.length; i++)
            _DenominationRow(
              key: ValueKey<int>(notes[i]),
              label: _fmt(notes[i]),
              subtotal: _fmt(notes[i] * (_counts[notes[i]] ?? 0)),
              autofocus: widget.autofocus && i == 0,
              onChanged: (int pieces) {
                setState(() => _counts[notes[i]] = pieces);
                _emit();
              },
            )
        else
          AppMoneyField(
            key: const ValueKey<String>('count_total'),
            currency: widget.currency,
            label: CashStrings.countedLabel.tr(),
            autofocus: widget.autofocus,
            onChanged: (Money? m) {
              setState(() => _typed = m?.minor ?? 0);
              _emit();
            },
          ),
        const Divider(),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                CashStrings.countTotal.tr(),
                style: context.type.subtitle.copyWith(color: c.textSecondary),
              ),
            ),
            Text(
              _fmt(_total),
              key: const ValueKey<String>('count_running_total'),
              style: context.type.numeric(context.type.title).copyWith(color: c.textPrimary),
            ),
          ],
        ),
        if (widget.helper)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: _grid ? CashStrings.countTypeTotal.tr() : CashStrings.countWithNotes.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => setState(() {
                _grid = !_grid;
                _emit();
              }),
            ),
          ),
      ],
    );
  }
}

class _DenominationRow extends StatelessWidget {
  const _DenominationRow({
    required this.label,
    required this.subtotal,
    required this.onChanged,
    required this.autofocus,
    super.key,
  });

  final String label;
  final String subtotal;
  final ValueChanged<int> onChanged;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Row(
      spacing: AppSizes.s12,
      children: <Widget>[
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: context.type.numeric(context.type.bodyStrong).copyWith(color: c.textPrimary),
          ),
        ),
        Text(CashStrings.times.tr(), style: context.type.body.copyWith(color: c.textSecondary)),
        SizedBox(
          width: 96,
          child: AppTextField(
            kind: AppTextFieldKind.number,
            autofocus: autofocus,
            placeholder: '0',
            help: CashStrings.countHelp.tr(),
            onChanged: (String v) =>
                onChanged(int.tryParse(v.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0),
          ),
        ),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Text(
              subtotal,
              style: context.type.numeric(context.type.body).copyWith(color: c.textSecondary),
            ),
          ),
        ),
      ],
    );
  }
}
