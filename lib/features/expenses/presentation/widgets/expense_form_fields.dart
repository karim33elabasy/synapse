import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/desk/presentation/widgets/day_panel.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/domain/rules/expense_rules.dart';
import 'package:synapse/features/expenses/presentation/manager/expense_form_cubit.dart';
import 'package:synapse/features/expenses/presentation/widgets/expense_labels.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';

/// The item as chips (the clinic's order).
class ExpenseCategoryChips extends StatelessWidget {
  const ExpenseCategoryChips({required this.state, required this.onPick, super.key});

  final ExpenseFormState state;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppInfoLabel(
          label: ExpenseStrings.formCategory.tr(),
          help: ExpenseStrings.formCategoryHelp.tr(),
          style: context.type.label,
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final ExpenseCategory c in state.categories)
              AppChip(
                key: ValueKey<String>('expense_form_category_${c.id}'),
                label: c.name(lang),
                selected: state.draft.categoryId == c.id,
                onPressed: () => onPick(c.id),
              ),
          ],
        ),
      ],
    );
  }
}

class ExpenseAmountField extends StatelessWidget {
  const ExpenseAmountField({
    required this.currency,
    required this.initialMinor,
    required this.onChanged,
    super.key,
  });

  final CurrencyCode currency;
  final int initialMinor;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) => AppMoneyField(
    key: const ValueKey<String>('expense_form_amount'),
    currency: currency,
    initial: initialMinor > 0 ? Money(initialMinor, currency) : null,
    label: ExpenseStrings.formAmount.tr(),
    help: ExpenseStrings.formAmountHelp.tr(),
    autofocus: true,
    onChanged: (Money? m) => onChanged(m?.minor ?? 0),
  );
}

/// "Use this amount from now on": changes the monthly bill's usual amount (FR-018).
class ExpenseUseAmountBox extends StatelessWidget {
  const ExpenseUseAmountBox({required this.value, required this.onChanged, super.key});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => AppCheckbox(
    key: const ValueKey<String>('expense_form_use_amount'),
    value: value,
    label: ExpenseStrings.formUseAmount.tr(),
    help: ExpenseStrings.formUseAmountHelp.tr(),
    onChanged: onChanged,
  );
}

/// The account: a fact when there is one, segments for a few, a list for more. A drawer needs the
/// open day, with a way to open it.
class ExpenseAccountField extends StatelessWidget {
  const ExpenseAccountField({required this.state, required this.onPick, super.key});

  final ExpenseFormState state;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final List<ExpenseAccount> all = state.accounts;
    String label(ExpenseAccount a) => ExpenseLabels.account(a, thisDrawerId: state.thisDrawerId);
    final Widget field;
    if (all.length <= 1) {
      field = AppInfoLabel(
        label: '${ExpenseStrings.formAccount.tr()}: ${all.isEmpty ? '' : label(all.first)}',
        help: ExpenseStrings.formAccountHelp.tr(),
        style: context.type.body,
      );
    } else if (all.length <= 4) {
      field = AppSegmented<String>(
        key: const ValueKey<String>('expense_form_account'),
        label: ExpenseStrings.formAccount.tr(),
        help: ExpenseStrings.formAccountHelp.tr(),
        segments: <AppSegment<String>>[
          for (final ExpenseAccount a in all) AppSegment<String>(value: a.id, label: label(a)),
        ],
        value: state.draft.accountId ?? all.first.id,
        onChanged: onPick,
      );
    } else {
      field = AppSelect<ExpenseAccount>(
        key: const ValueKey<String>('expense_form_account'),
        items: all,
        labelOf: label,
        value: state.account,
        placeholder: ExpenseStrings.templatesChoose.tr(),
        label: ExpenseStrings.formAccount.tr(),
        help: ExpenseStrings.formAccountHelp.tr(),
        onChanged: (ExpenseAccount a) => onPick(a.id),
      );
    }
    final bool closed = state.loaded && state.drawer && state.openDayId == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        field,
        if (closed)
          Row(
            spacing: AppSizes.s12,
            children: <Widget>[
              Expanded(
                child: Text(
                  ExpenseStrings.formNoDay.tr(),
                  style: context.type.body.copyWith(color: context.colors.warning),
                ),
              ),
              AppButton(
                key: const ValueKey<String>('expense_form_open_day'),
                label: ExpenseStrings.formOpenDay.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => unawaited(openCashDay(context)),
              ),
            ],
          ),
      ],
    );
  }
}

/// The date: today back to the role's limit (7 days at most).
class ExpenseDateField extends StatelessWidget {
  const ExpenseDateField({
    required this.today,
    required this.daysBack,
    required this.onDate,
    super.key,
  });

  final DateTime today;
  final int daysBack;
  final ValueChanged<DateTime?> onDate;

  @override
  Widget build(BuildContext context) => AppDateField(
    key: const ValueKey<String>('expense_form_date'),
    label: ExpenseStrings.formDate.tr(),
    help: ExpenseStrings.formDateHelp.tr(),
    placeholder: ExpenseStrings.formDateToday.tr(),
    optionalTag: ExpenseStrings.formOptional.tr(),
    firstDate: today.subtract(Duration(days: daysBack)),
    lastDate: today,
    onDateParsed: onDate,
  );
}

/// Paid to (with recent names), reference, doctor and note.
class ExpenseTextFields extends StatefulWidget {
  const ExpenseTextFields({
    required this.state,
    required this.cubit,
    required this.currency,
    super.key,
  });

  final ExpenseFormState state;
  final ExpenseFormCubit cubit;
  final CurrencyCode currency;

  @override
  State<ExpenseTextFields> createState() => _ExpenseTextFieldsState();
}

class _ExpenseTextFieldsState extends State<ExpenseTextFields> {
  late final TextEditingController _paidTo = TextEditingController(text: widget.state.draft.paidTo);
  late final TextEditingController _reference = TextEditingController(
    text: widget.state.draft.reference,
  );
  late final TextEditingController _note = TextEditingController(text: widget.state.draft.note);

  @override
  void dispose() {
    _paidTo.dispose();
    _reference.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ExpenseFormState s = widget.state;
    final ExpenseFormCubit cubit = widget.cubit;
    final String typed = _paidTo.text.trim();
    final List<String> suggest = s.payees.where((String p) => p != typed).take(5).toList();
    final Map<String, DoctorEntity> doctors = <String, DoctorEntity>{
      for (final DoctorEntity d in s.doctors) d.id: d,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        if (s.vendors.isNotEmpty || s.draft.vendorId != null)
          ExpenseVendorField(
            state: s,
            currency: widget.currency,
            onVendor: (String? id) => setState(() {
              cubit.setVendor(id);
              _paidTo.text = cubit.state.draft.paidTo;
            }),
            onPays: cubit.setPaysVendor,
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            AppTextField(
              key: const ValueKey<String>('expense_form_paid_to'),
              controller: _paidTo,
              label: ExpenseStrings.formPaidTo.tr(),
              help: ExpenseStrings.formPaidToHelp.tr(),
              optionalTag: ExpenseStrings.formOptional.tr(),
              maxLength: ExpenseRules.maxPaidTo,
              onChanged: (String v) => setState(() => cubit.setPaidTo(v)),
            ),
            if (suggest.isNotEmpty)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  for (final String p in suggest)
                    AppChip(
                      label: p,
                      onPressed: () => setState(() {
                        _paidTo.text = p;
                        cubit.setPaidTo(p);
                      }),
                    ),
                ],
              ),
          ],
        ),
        AppTextField(
          key: const ValueKey<String>('expense_form_reference'),
          controller: _reference,
          label: ExpenseStrings.formReference.tr(),
          help: ExpenseStrings.formReferenceHelp.tr(),
          optionalTag: ExpenseStrings.formOptional.tr(),
          maxLength: ExpenseRules.maxReference,
          ltr: true,
          onChanged: cubit.setReference,
        ),
        // Only an item charged to doctors (lab work, materials) may name one (owner finding 1).
        if (doctors.isNotEmpty && cubit.forDoctor)
          AppSelect<String>(
            key: const ValueKey<String>('expense_form_doctor'),
            items: <String>['', ...doctors.keys],
            labelOf: (String id) =>
                id.isEmpty ? ExpenseStrings.formNoDoctor.tr() : doctors[id]!.displayName,
            value: s.draft.doctorId ?? '',
            placeholder: ExpenseStrings.formNoDoctor.tr(),
            label: ExpenseStrings.formDoctor.tr(),
            help: ExpenseStrings.formDoctorHelp.tr(),
            onChanged: (String id) => cubit.setDoctor(id.isEmpty ? null : id),
          ),
        AppTextField(
          key: const ValueKey<String>('expense_form_note'),
          controller: _note,
          kind: AppTextFieldKind.multiline,
          label: ExpenseStrings.formNote.tr(),
          help: ExpenseStrings.formNoteHelp.tr(),
          optionalTag: ExpenseStrings.formOptional.tr(),
          maxLength: ExpenseRules.maxNote,
          onChanged: cubit.setNote,
        ),
      ],
    );
  }
}

/// VAT included (0 to the amount) and the supplier's tax number, when the clinic records VAT.
class ExpenseVatFields extends StatefulWidget {
  const ExpenseVatFields({
    required this.currency,
    required this.state,
    required this.cubit,
    super.key,
  });

  final CurrencyCode currency;
  final ExpenseFormState state;
  final ExpenseFormCubit cubit;

  @override
  State<ExpenseVatFields> createState() => _ExpenseVatFieldsState();
}

class _ExpenseVatFieldsState extends State<ExpenseVatFields> {
  late final TextEditingController _taxNo = TextEditingController(
    text: widget.state.draft.supplierTaxNo,
  );

  @override
  void dispose() {
    _taxNo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final int? vat = widget.state.draft.vatMinor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppMoneyField(
          key: const ValueKey<String>('expense_form_vat'),
          currency: widget.currency,
          initial: vat == null ? null : Money(vat, widget.currency),
          label: ExpenseStrings.formVat.tr(),
          help: ExpenseStrings.formVatHelp.tr(),
          onChanged: (Money? m) => widget.cubit.setVat(m?.minor),
        ),
        AppTextField(
          key: const ValueKey<String>('expense_form_tax_no'),
          controller: _taxNo,
          label: ExpenseStrings.formTaxNo.tr(),
          help: ExpenseStrings.formTaxNoHelp.tr(),
          optionalTag: ExpenseStrings.formOptional.tr(),
          maxLength: ExpenseRules.maxTaxNo,
          ltr: true,
          onChanged: widget.cubit.setTaxNo,
        ),
      ],
    );
  }
}

/// The vendor a one-off expense is for (lab, supplier, company), and whether it pays their bills
/// (lowers what the clinic owes them) or is a purchase paid on the spot.
class ExpenseVendorField extends StatelessWidget {
  const ExpenseVendorField({
    required this.state,
    required this.currency,
    required this.onVendor,
    required this.onPays,
    super.key,
  });

  final ExpenseFormState state;
  final CurrencyCode currency;
  final ValueChanged<String?> onVendor;
  final ValueChanged<bool> onPays;

  @override
  Widget build(BuildContext context) {
    final Vendor? chosen = state.vendor;
    final int owed = chosen == null ? 0 : (state.vendorTotals[chosen.id]?.owedMinor ?? 0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppSelect<Vendor?>(
          key: const ValueKey<String>('expense_form_vendor'),
          items: <Vendor?>[null, ...state.vendors],
          labelOf: (Vendor? v) => v?.name ?? VendorStrings.formVendorNone.tr(),
          value: chosen,
          placeholder: VendorStrings.formVendorNone.tr(),
          label: VendorStrings.formVendor.tr(),
          help: VendorStrings.formVendorHelp.tr(),
          onChanged: (Vendor? v) => onVendor(v?.id),
        ),
        if (chosen != null) ...<Widget>[
          AppSegmented<bool>(
            key: const ValueKey<String>('expense_form_vendor_mode'),
            label: VendorStrings.formVendorMode.tr(),
            help: VendorStrings.formVendorModeHelp.tr(),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: true, label: VendorStrings.formVendorPays.tr()),
              AppSegment<bool>(value: false, label: VendorStrings.formVendorSpot.tr()),
            ],
            value: state.draft.paysVendor,
            onChanged: onPays,
          ),
          Text(
            owed > 0
                ? VendorStrings.formVendorOwed.tr(
                    args: <String>[ExpenseLabels.money(owed, currency)],
                  )
                : VendorStrings.formVendorNothingOwed.tr(),
            key: const ValueKey<String>('expense_form_vendor_owed'),
            style: context.type.caption.copyWith(color: context.colors.textMuted),
          ),
        ],
      ],
    );
  }
}
