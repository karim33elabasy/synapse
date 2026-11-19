import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';

/// Adds ([template] null) or edits a monthly bill. Returns the bill to save, or null.
Future<ExpenseTemplate?> showTemplateDialog(
  BuildContext context, {
  required ExpenseTemplate? template,
  required List<ExpenseCategory> categories,
  required List<ExpenseAccount> accounts,
  required CurrencyCode currency,
  required ExpenseTemplate Function() blank,
}) => showDialog<ExpenseTemplate>(
  context: context,
  barrierColor: context.colors.scrim,
  builder: (BuildContext _) => _TemplateDialog(
    start: template ?? blank(),
    isNew: template == null,
    categories: categories,
    accounts: accounts,
    currency: currency,
  ),
);

class _TemplateDialog extends StatefulWidget {
  const _TemplateDialog({
    required this.start,
    required this.isNew,
    required this.categories,
    required this.accounts,
    required this.currency,
  });

  final ExpenseTemplate start;
  final bool isNew;
  final List<ExpenseCategory> categories;
  final List<ExpenseAccount> accounts;
  final CurrencyCode currency;

  @override
  State<_TemplateDialog> createState() => _TemplateDialogState();
}

class _TemplateDialogState extends State<_TemplateDialog> {
  late ExpenseTemplate _t = widget.start;
  late final TextEditingController _paidTo = TextEditingController(text: widget.start.paidTo ?? '');
  late final TextEditingController _note = TextEditingController(text: widget.start.note ?? '');

  @override
  void dispose() {
    _paidTo.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Why Save is off, or null.
  String? get _why {
    if (!widget.categories.any((ExpenseCategory c) => c.id == _t.categoryId)) {
      return ExpenseStrings.templatesWhyCategory.tr();
    }
    if (_t.amountMinor <= 0) {
      return ExpenseStrings.templatesWhyAmount.tr();
    }
    if (!widget.accounts.any((ExpenseAccount a) => a.id == _t.accountId)) {
      return ExpenseStrings.templatesWhyAccount.tr();
    }
    if (_paidTo.text.trim().length > ExpenseRules.maxPaidTo ||
        _note.text.trim().length > ExpenseRules.maxNote) {
      return ExpenseStrings.formWhyTooLong.tr();
    }
    return null;
  }

  void _save() {
    if (_why == null) {
      Navigator.of(context).pop(
        ExpenseTemplate(
          id: _t.id,
          branchId: _t.branchId,
          categoryId: _t.categoryId,
          amountMinor: _t.amountMinor,
          accountId: _t.accountId,
          dayOfMonth: _t.dayOfMonth,
          paidTo: _paidTo.text.trim(),
          note: _note.text.trim(),
          isActive: _t.isActive,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    // An item turned off later stays shown on the bill that uses it.
    final List<ExpenseCategory> items = <ExpenseCategory>[
      for (final ExpenseCategory c in widget.categories)
        if (c.isActive || c.id == _t.categoryId) c,
    ];
    final Map<String, ExpenseCategory> byId = <String, ExpenseCategory>{
      for (final ExpenseCategory c in items) c.id: c,
    };
    final Map<String, ExpenseAccount> accounts = <String, ExpenseAccount>{
      for (final ExpenseAccount a in widget.accounts) a.id: a,
    };
    final String? why = _why;
    return AppDialog(
      title: (widget.isNew ? ExpenseStrings.templatesNewTitle : ExpenseStrings.templatesEditTitle)
          .tr(),
      body: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppSelect<String>(
              key: const ValueKey<String>('expense_template_category'),
              items: byId.keys.toList(),
              labelOf: (String id) => byId[id]?.name(lang) ?? '',
              value: byId.containsKey(_t.categoryId) ? _t.categoryId : null,
              placeholder: ExpenseStrings.templatesChoose.tr(),
              label: ExpenseStrings.templatesCategory.tr(),
              help: ExpenseStrings.templatesCategoryHelp.tr(),
              onChanged: (String v) => setState(() => _t = _t.copyWith(categoryId: v)),
            ),
            AppMoneyField(
              key: const ValueKey<String>('expense_template_amount'),
              currency: widget.currency,
              initial: _t.amountMinor > 0 ? Money(_t.amountMinor, widget.currency) : null,
              label: ExpenseStrings.templatesAmount.tr(),
              help: ExpenseStrings.templatesAmountHelp.tr(),
              autofocus: true,
              onChanged: (Money? m) => setState(() => _t = _t.copyWith(amountMinor: m?.minor ?? 0)),
            ),
            AppSelect<String>(
              key: const ValueKey<String>('expense_template_account'),
              items: accounts.keys.toList(),
              labelOf: (String id) =>
                  accounts[id] == null ? '' : ExpenseLabels.account(accounts[id]!),
              value: accounts.containsKey(_t.accountId) ? _t.accountId : null,
              placeholder: ExpenseStrings.templatesChoose.tr(),
              label: ExpenseStrings.templatesAccount.tr(),
              help: ExpenseStrings.templatesAccountHelp.tr(),
              onChanged: (String v) => setState(() => _t = _t.copyWith(accountId: v)),
            ),
            AppTextField(
              key: const ValueKey<String>('expense_template_paid_to'),
              controller: _paidTo,
              label: ExpenseStrings.templatesPaidTo.tr(),
              help: ExpenseStrings.templatesPaidToHelp.tr(),
              optionalTag: ExpenseStrings.formOptional.tr(),
              maxLength: ExpenseRules.maxPaidTo,
              onChanged: (_) => setState(() {}),
            ),
            AppSelect<int>(
              key: const ValueKey<String>('expense_template_day'),
              items: <int>[for (int d = 1; d <= 28; d++) d, 0],
              labelOf: ExpenseLabels.day,
              value: _t.dayOfMonth,
              placeholder: ExpenseStrings.templatesChoose.tr(),
              label: ExpenseStrings.templatesDay.tr(),
              help: ExpenseStrings.templatesDayHelp.tr(),
              onChanged: (int v) => setState(() => _t = _t.copyWith(dayOfMonth: v)),
            ),
            AppTextField(
              key: const ValueKey<String>('expense_template_note'),
              controller: _note,
              kind: AppTextFieldKind.multiline,
              label: ExpenseStrings.templatesNote.tr(),
              help: ExpenseStrings.templatesNoteHelp.tr(),
              optionalTag: ExpenseStrings.formOptional.tr(),
              maxLength: ExpenseRules.maxNote,
              onChanged: (_) => setState(() {}),
            ),
            AppCheckbox(
              key: const ValueKey<String>('expense_template_active'),
              value: _t.isActive,
              label: ExpenseStrings.templatesActive.tr(),
              help: ExpenseStrings.templatesActiveHelp.tr(),
              onChanged: (bool v) => setState(() => _t = _t.copyWith(isActive: v)),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('expense_template_save'),
          label: ExpenseStrings.templatesSave.tr(),
          disabledReason: why,
          onPressed: why == null ? _save : null,
        ),
      ],
    );
  }
}
