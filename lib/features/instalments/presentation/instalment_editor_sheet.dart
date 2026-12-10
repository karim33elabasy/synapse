import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/instalment_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';

/// What the editor saves: the agreed total and the rows (they add up to it), and an optional note.
typedef InstalmentSave = Future<bool> Function({
  required int totalMinor,
  required List<Instalment> rows,
  String? note,
});

/// "Instalment plan": a down payment, N monthly instalments split equally (whole amounts; the last one takes
/// what is left), every date and amount editable; Save only when the rows add up to the total, to the piastre.
Future<bool?> openInstalmentEditor(
  BuildContext context, {
  required CurrencyCode currency,
  required DateTime today,
  required InstalmentSave save,
  int? totalMinor,
  bool totalEditable = false,
  String? invoiceLabel,
  List<Instalment> initial = const <Instalment>[],
  String? note,
  bool showBillingHint = false,
  Widget? footer,
}) => showAppSideSheet<bool>(
  context,
  width: AppSizes.sheetWide,
  builder: (BuildContext _) => InstalmentEditorSheet(
    currency: currency,
    today: today,
    save: save,
    totalMinor: totalMinor,
    totalEditable: totalEditable,
    invoiceLabel: invoiceLabel,
    initial: initial,
    note: note,
    showBillingHint: showBillingHint,
    footer: footer,
  ),
);

class InstalmentEditorSheet extends StatefulWidget {
  const InstalmentEditorSheet({
    required this.currency,
    required this.today,
    required this.save,
    this.totalMinor,
    this.totalEditable = false,
    this.invoiceLabel,
    this.initial = const <Instalment>[],
    this.note,
    this.showBillingHint = false,
    this.footer,
    super.key,
  });

  /// Shown under the note (the doctor's earning mode on this agreement, specs/032 §E).
  final Widget? footer;

  final CurrencyCode currency;
  final DateTime today;
  final InstalmentSave save;

  /// The invoice's total (fixed) or the plan's estimate (a starting value when [totalEditable]).
  final int? totalMinor;
  final bool totalEditable;

  /// "Invoice X: 12,000 EGP" shown instead of the total field.
  final String? invoiceLabel;
  final List<Instalment> initial;
  final String? note;

  /// A plan not billed as one invoice yet: say how it is billed.
  final bool showBillingHint;

  @override
  State<InstalmentEditorSheet> createState() => _InstalmentEditorSheetState();
}

class _InstalmentEditorSheetState extends State<InstalmentEditorSheet> {
  static const List<int> _counts = <int>[
    1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 15, 18, 20, 24, 30, 36, //
  ];

  late int _total = widget.totalMinor ?? 0;
  int _down = 0;
  late int _count = widget.initial.isEmpty
      ? 6
      : widget.initial.where((Instalment r) => !r.isDown).length.clamp(1, 36);
  late DateTime _first = InstalmentDates.addMonths(InstalmentDates.day(widget.today), 1);
  late List<Instalment> _rows = List<Instalment>.of(widget.initial);

  /// Bumped on every re-split so the row fields start again from the new values.
  int _generation = 0;
  late final TextEditingController _note = TextEditingController(text: widget.note ?? '');
  late final TextEditingController _firstText = TextEditingController(
    text: DateInput.format(_first),
  );
  bool _busy = false;
  bool _failed = false;

  int get _roundMinor {
    int r = 1;
    for (int i = 0; i < widget.currency.exponent; i++) {
      r *= 10;
    }
    return r;
  }

  @override
  void initState() {
    super.initState();
    if (_rows.isEmpty && _total > 0) {
      _split();
    }
  }

  @override
  void dispose() {
    _note.dispose();
    _firstText.dispose();
    super.dispose();
  }

  void _split() {
    _rows = InstalmentSplit.equal(
      totalMinor: _total,
      downMinor: _down,
      count: _count,
      firstDue: _first,
      downOn: widget.today,
      roundMinor: _roundMinor,
    );
    _generation++;
  }

  String _fmt(int minor) => MoneyFormat.amount(Money(minor, widget.currency));

  String? get _why {
    if (_total <= 0) {
      return InstalmentStrings.editorWhyTotal.tr();
    }
    return switch (InstalmentSplit.check(_rows, _total)) {
      InstalmentProblem.empty => InstalmentStrings.editorWhyRows.tr(),
      InstalmentProblem.zeroRow => InstalmentStrings.editorWhyZero.tr(),
      InstalmentProblem.short || InstalmentProblem.over => InstalmentStrings.editorWhySum.tr(),
      null => null,
    };
  }

  Future<void> _save() async {
    if (_busy || _why != null) {
      return;
    }
    setState(() {
      _busy = true;
      _failed = false;
    });
    final List<Instalment> rows = List<Instalment>.of(_rows)
      ..sort((Instalment a, Instalment b) => a.seq.compareTo(b.seq));
    final bool ok = await widget.save(totalMinor: _total, rows: rows, note: _note.text);
    if (!mounted) {
      return;
    }
    if (!ok) {
      setState(() {
        _busy = false;
        _failed = true;
      });
      return;
    }
    AppToast.show(context, message: InstalmentStrings.editorSaved.tr(), tone: AppTone.success);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String? why = _why;
    final int sum = InstalmentSplit.sum(_rows);
    final int diff = _total - sum;
    return AppSideSheet(
      title: InstalmentStrings.editorTitle.tr(),
      closeTooltip: InstalmentStrings.editorClose.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          AppButton(
            key: const ValueKey<String>('instalment_save'),
            label: InstalmentStrings.editorSave.tr(),
            isLoading: _busy,
            disabledReason: why,
            onPressed: why != null || _busy ? null : () => unawaited(_save()),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(
            InstalmentStrings.editorIntro.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
          if (widget.totalEditable)
            AppMoneyField(
              key: const ValueKey<String>('instalment_total'),
              currency: widget.currency,
              initial: _total > 0 ? Money(_total, widget.currency) : null,
              label: InstalmentStrings.editorTotal.tr(),
              help: InstalmentStrings.editorTotalHelp.tr(),
              onChanged: (Money? m) => setState(() => _total = m?.minor ?? 0),
            )
          else
            Text(
              widget.invoiceLabel ?? _fmt(_total),
              key: const ValueKey<String>('instalment_total_fixed'),
              style: context.type.bodyStrong.copyWith(color: c.textPrimary),
            ),
          if (widget.showBillingHint)
            Text(
              InstalmentStrings.editorBilling.tr(),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          Wrap(
            spacing: AppSizes.s12,
            runSpacing: AppSizes.s12,
            crossAxisAlignment: WrapCrossAlignment.end,
            children: <Widget>[
              SizedBox(
                width: 200,
                child: AppMoneyField(
                  key: const ValueKey<String>('instalment_down'),
                  currency: widget.currency,
                  label: InstalmentStrings.editorDown.tr(),
                  help: InstalmentStrings.editorDownHelp.tr(),
                  onChanged: (Money? m) => setState(() => _down = m?.minor ?? 0),
                ),
              ),
              SizedBox(
                width: 160,
                child: AppSelect<int>(
                  key: const ValueKey<String>('instalment_count'),
                  items: _counts,
                  labelOf: (int n) => '$n',
                  value: _count,
                  placeholder: '$_count',
                  label: InstalmentStrings.editorCount.tr(),
                  help: InstalmentStrings.editorCountHelp.tr(),
                  onChanged: (int n) => setState(() => _count = n),
                ),
              ),
              SizedBox(
                width: 200,
                child: AppDateField(
                  key: const ValueKey<String>('instalment_first'),
                  controller: _firstText,
                  label: InstalmentStrings.editorFirst.tr(),
                  help: InstalmentStrings.editorFirstHelp.tr(),
                  firstDate: widget.today,
                  lastDate: widget.today.add(const Duration(days: 3660)),
                  onDateParsed: (DateTime? d) {
                    if (d != null) {
                      _first = InstalmentDates.day(d);
                    }
                  },
                ),
              ),
              AppButton(
                key: const ValueKey<String>('instalment_split'),
                label: InstalmentStrings.editorSplit.tr(),
                variant: AppButtonVariant.secondary,
                disabledReason: _total <= 0 ? InstalmentStrings.editorWhyTotal.tr() : null,
                onPressed: _total <= 0 ? null : () => setState(_split),
              ),
            ],
          ),
          for (int i = 0; i < _rows.length; i++)
            _RowEditor(
              key: ValueKey<String>('instalment_row_${_generation}_${_rows[i].seq}'),
              row: _rows[i],
              currency: widget.currency,
              today: widget.today,
              onChanged: (Instalment r) => setState(() => _rows[i] = r),
            ),
          if (_rows.isNotEmpty)
            Text(
              diff == 0
                  ? InstalmentStrings.editorSumOk.tr()
                  : diff > 0
                  ? InstalmentStrings.editorSumShort.tr(args: <String>[_fmt(diff)])
                  : InstalmentStrings.editorSumOver.tr(args: <String>[_fmt(-diff)]),
              key: const ValueKey<String>('instalment_sum'),
              style: context.type.bodyStrong.copyWith(color: diff == 0 ? c.success : c.danger),
            ),
          AppTextField(
            key: const ValueKey<String>('instalment_note'),
            controller: _note,
            label: InstalmentStrings.editorNote.tr(),
            optionalTag: InstalmentStrings.editorOptional.tr(),
            maxLength: 300,
          ),
          ?widget.footer,
          if (_failed)
            Text(
              InstalmentStrings.editorFailed.tr(),
              key: const ValueKey<String>('instalment_failed'),
              style: context.type.body.copyWith(color: c.danger),
            ),
        ],
      ),
    );
  }
}

class _RowEditor extends StatefulWidget {
  const _RowEditor({
    required this.row,
    required this.currency,
    required this.today,
    required this.onChanged,
    super.key,
  });

  final Instalment row;
  final CurrencyCode currency;
  final DateTime today;
  final ValueChanged<Instalment> onChanged;

  @override
  State<_RowEditor> createState() => _RowEditorState();
}

class _RowEditorState extends State<_RowEditor> {
  late final TextEditingController _date = TextEditingController(
    text: DateInput.format(widget.row.dueOn),
  );

  @override
  void dispose() {
    _date.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final Instalment row = widget.row;
    final CurrencyCode currency = widget.currency;
    final DateTime today = widget.today;
    final ValueChanged<Instalment> onChanged = widget.onChanged;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: AppSizes.s12,
      children: <Widget>[
        SizedBox(
          width: 110,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: Text(
              row.isDown
                  ? InstalmentStrings.editorRowDown.tr()
                  : InstalmentStrings.editorRowN.tr(args: <String>['${row.seq}']),
              style: context.type.bodyStrong.copyWith(color: c.textPrimary),
            ),
          ),
        ),
        Expanded(
          child: AppDateField(
            key: ValueKey<String>('instalment_row_date_${row.seq}'),
            controller: _date,
            label: InstalmentStrings.editorRowDate.tr(),
            firstDate: today.subtract(const Duration(days: 366)),
            lastDate: today.add(const Duration(days: 3660)),
            onDateParsed: (DateTime? d) {
              if (d != null) {
                onChanged(row.copyWith(dueOn: InstalmentDates.day(d)));
              }
            },
          ),
        ),
        Expanded(
          child: AppMoneyField(
            key: ValueKey<String>('instalment_row_amount_${row.seq}'),
            currency: currency,
            initial: Money(row.amountMinor, currency),
            label: InstalmentStrings.editorRowAmount.tr(),
            onChanged: (Money? m) => onChanged(row.copyWith(amountMinor: m?.minor ?? 0)),
          ),
        ),
      ],
    );
  }
}
