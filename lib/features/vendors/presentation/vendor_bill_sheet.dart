import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/presentation/widgets/bill_photo_field.dart';
import 'package:synapse/features/expenses/presentation/widgets/linked_line_field.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';

/// What the bill sheet needs from outside: where pictures are kept and how the bill is saved.
class VendorBillDeps {
  const VendorBillDeps({
    required this.currency,
    required this.today,
    required this.categories,
    required this.doctors,
    required this.save,
    this.keepFile,
    this.discardFile,
    this.linkableLines,
  });

  final CurrencyCode currency;
  final DateTime today;
  final List<ExpenseCategory> categories;

  /// Doctor id → name.
  final Map<String, String> doctors;

  /// Saves the bill; returns the failure, or null when it was saved.
  final Future<Failure?> Function(VendorBillDraft draft) save;

  /// Keeps a picture or PDF on this PC until it is uploaded (null: no files on this PC).
  final Future<String> Function(Uint8List bytes, {String extension})? keepFile;
  final Future<void> Function(String localPath)? discardFile;

  /// The patients' services a lab bill can be linked to (null hides the field).
  final WatchLinkableLinesUsecase? linkableLines;
}

/// "Record a bill" from a vendor: an amount the clinic now owes, with the bill's day, its number, the
/// expense item, and for a lab the patient's service it is for (the doctor's share then takes the real
/// lab cost). Nothing is paid here: paying is a separate step from a money account.
Future<void> openVendorBillSheet(
  BuildContext context, {
  required Vendor vendor,
  required VendorBillDeps deps,
}) => showAppSideSheet<void>(
  context,
  width: AppSizes.sheetWide,
  builder: (BuildContext _) => VendorBillSheet(vendor: vendor, deps: deps),
);

class VendorBillSheet extends StatefulWidget {
  const VendorBillSheet({required this.vendor, required this.deps, super.key});

  final Vendor vendor;
  final VendorBillDeps deps;

  @override
  State<VendorBillSheet> createState() => _VendorBillSheetState();
}

class _VendorBillSheetState extends State<VendorBillSheet> {
  late VendorBillDraft _d = VendorBillDraft(
    vendorId: widget.vendor.id,
    categoryId: _usable(widget.vendor.defaultCategoryId),
  );
  final TextEditingController _reference = TextEditingController();
  final TextEditingController _note = TextEditingController();
  bool _busy = false;
  bool _saved = false;
  String? _failureKey;

  String? _usable(String? id) =>
      widget.deps.categories.any((ExpenseCategory c) => c.id == id && c.isActive) ? id : null;

  ExpenseCategory? get _category =>
      widget.deps.categories.where((ExpenseCategory c) => c.id == _d.categoryId).firstOrNull;

  /// The bill may name a doctor or a patient's service: a doctor's item, or a lab's bill with no item.
  bool get _forDoctor => _category?.forDoctor ?? widget.vendor.isLab;

  @override
  void dispose() {
    _reference.dispose();
    _note.dispose();
    // A file chosen but never saved is not left on the PC.
    final String? left = _d.photoLocalPath;
    if (!_saved && left != null) {
      unawaited(widget.deps.discardFile?.call(left));
    }
    super.dispose();
  }

  String? get _why {
    if (_d.amountMinor <= 0) {
      return VendorStrings.billWhyAmount.tr();
    }
    if (_reference.text.trim().length > VendorBillDraft.maxReference ||
        _note.text.trim().length > VendorBillDraft.maxNote) {
      return VendorStrings.billWhyLong.tr();
    }
    final DateTime? due = _d.dueOn;
    final DateTime on = _d.billedOn ?? widget.deps.today;
    if (due != null && due.isBefore(DateTime(on.year, on.month, on.day))) {
      return VendorStrings.billWhyDue.tr();
    }
    return null;
  }

  void _setPhoto(String? path) {
    final String? old = _d.photoLocalPath;
    if (old != null && old != path) {
      unawaited(widget.deps.discardFile?.call(old));
    }
    setState(() => _d = _d.copyWith(photoLocalPath: () => path));
  }

  void _setCategory(String id) => setState(() {
    final bool same = _d.categoryId == id;
    _d = _d.copyWith(categoryId: () => same ? null : id);
    if (!_forDoctor) {
      _d = _d.copyWith(doctorId: () => null, invoiceLineId: () => null);
    }
  });

  Future<void> _save() async {
    if (_busy || _why != null) {
      return;
    }
    setState(() {
      _busy = true;
      _failureKey = null;
    });
    final VendorBillDraft d = _d.copyWith(reference: _reference.text, note: _note.text);
    final Failure? f = await widget.deps.save(
      _forDoctor ? d : d.copyWith(doctorId: () => null, invoiceLineId: () => null),
    );
    if (!mounted) {
      return;
    }
    if (f != null) {
      setState(() {
        _busy = false;
        _failureKey = f.messageKey;
      });
      return;
    }
    _saved = true;
    AppToast.show(context, message: VendorStrings.billSaved.tr(), tone: AppTone.success);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final VendorBillDeps deps = widget.deps;
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    final String? why = _why;
    final List<ExpenseCategory> items = <ExpenseCategory>[
      for (final ExpenseCategory x in deps.categories)
        if (x.isActive) x,
    ];
    final Future<String> Function(Uint8List bytes, {String extension})? keep = deps.keepFile;
    return AppSideSheet(
      title: VendorStrings.billTitle.tr(args: <String>[widget.vendor.name]),
      closeTooltip: VendorStrings.formClose.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          AppButton(
            key: const ValueKey<String>('vendor_bill_save'),
            label: VendorStrings.billSave.tr(),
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
            VendorStrings.billIntro.tr(),
            style: context.type.body.copyWith(color: c.textSecondary),
          ),
          AppMoneyField(
            key: const ValueKey<String>('vendor_bill_amount'),
            currency: deps.currency,
            label: VendorStrings.billAmount.tr(),
            help: VendorStrings.billAmountHelp.tr(),
            autofocus: true,
            onChanged: (Money? m) => setState(() => _d = _d.copyWith(amountMinor: m?.minor ?? 0)),
          ),
          AppDateField(
            key: const ValueKey<String>('vendor_bill_date'),
            label: VendorStrings.billDate.tr(),
            help: VendorStrings.billDateHelp.tr(),
            placeholder: VendorStrings.billDateToday.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            firstDate: deps.today.subtract(const Duration(days: 730)),
            lastDate: deps.today,
            onDateParsed: (DateTime? d) => setState(() => _d = _d.copyWith(billedOn: () => d)),
          ),
          AppDateField(
            key: const ValueKey<String>('vendor_bill_due'),
            label: VendorStrings.billDue.tr(),
            help: VendorStrings.billDueHelp.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            firstDate: deps.today.subtract(const Duration(days: 730)),
            lastDate: deps.today.add(const Duration(days: 730)),
            onDateParsed: (DateTime? d) => setState(() => _d = _d.copyWith(dueOn: () => d)),
          ),
          AppTextField(
            key: const ValueKey<String>('vendor_bill_reference'),
            controller: _reference,
            label: VendorStrings.billReference.tr(),
            help: VendorStrings.billReferenceHelp.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            maxLength: VendorBillDraft.maxReference,
            ltr: true,
            onChanged: (_) => setState(() {}),
          ),
          if (items.isNotEmpty)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s8,
              children: <Widget>[
                AppInfoLabel(
                  label: VendorStrings.billCategory.tr(),
                  help: VendorStrings.billCategoryHelp.tr(),
                  style: context.type.label,
                ),
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s8,
                  children: <Widget>[
                    for (final ExpenseCategory x in items)
                      AppChip(
                        key: ValueKey<String>('vendor_bill_category_${x.id}'),
                        label: x.name(lang),
                        selected: _d.categoryId == x.id,
                        onPressed: () => _setCategory(x.id),
                      ),
                  ],
                ),
              ],
            ),
          if (_forDoctor && deps.linkableLines != null)
            LinkedLineField(
              watch: deps.linkableLines!,
              today: deps.today,
              value: _d.invoiceLineId,
              onChanged: (String? id) => setState(
                () => _d = _d.copyWith(
                  invoiceLineId: () => id,
                  doctorId: id == null ? null : () => null,
                ),
              ),
            ),
          if (_forDoctor && _d.invoiceLineId == null && deps.doctors.isNotEmpty)
            AppSelect<String>(
              key: const ValueKey<String>('vendor_bill_doctor'),
              items: <String>['', ...deps.doctors.keys],
              labelOf: (String id) =>
                  id.isEmpty ? VendorStrings.billNoDoctor.tr() : deps.doctors[id]!,
              value: _d.doctorId ?? '',
              placeholder: VendorStrings.billNoDoctor.tr(),
              label: VendorStrings.billDoctor.tr(),
              help: VendorStrings.billDoctorHelp.tr(),
              onChanged: (String id) =>
                  setState(() => _d = _d.copyWith(doctorId: () => id.isEmpty ? null : id)),
            ),
          AppTextField(
            key: const ValueKey<String>('vendor_bill_note'),
            controller: _note,
            kind: AppTextFieldKind.multiline,
            label: VendorStrings.billNote.tr(),
            help: VendorStrings.billNoteHelp.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            maxLength: VendorBillDraft.maxNote,
            onChanged: (_) => setState(() {}),
          ),
          if (keep != null)
            BillPhotoField(localPath: _d.photoLocalPath, onChanged: _setPhoto, keep: keep),
          if (_failureKey != null)
            Text(
              _failureKey!.tr(),
              key: const ValueKey<String>('vendor_bill_failure'),
              style: context.type.body.copyWith(color: c.danger),
            ),
        ],
      ),
    );
  }
}
