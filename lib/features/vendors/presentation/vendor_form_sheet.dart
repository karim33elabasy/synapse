import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/presentation/vendor_words.dart';
import 'package:uuid/uuid.dart';

/// Opens the vendor's card to add one ([vendor] null) or change it. Returns the saved card, or null
/// when it was closed. [save] returns the failure, or null when it was saved; [defaultCategoryFor]
/// gives the expense item a new vendor of a kind is paid under.
Future<Vendor?> openVendorForm(
  BuildContext context, {
  required List<ExpenseCategory> categories,
  required Future<Failure?> Function(Vendor vendor) save,
  required String? Function(VendorKind kind) defaultCategoryFor,
  Vendor? vendor,
  String initialName = '',
}) => showAppSideSheet<Vendor>(
  context,
  builder: (BuildContext _) => VendorFormSheet(
    vendor: vendor,
    initialName: initialName,
    categories: categories,
    save: save,
    defaultCategoryFor: defaultCategoryFor,
  ),
);

class VendorFormSheet extends StatefulWidget {
  const VendorFormSheet({
    required this.categories,
    required this.save,
    required this.defaultCategoryFor,
    this.vendor,
    this.initialName = '',
    super.key,
  });

  final Vendor? vendor;
  final String initialName;
  final List<ExpenseCategory> categories;
  final Future<Failure?> Function(Vendor vendor) save;
  final String? Function(VendorKind kind) defaultCategoryFor;

  @override
  State<VendorFormSheet> createState() => _VendorFormSheetState();
}

class _VendorFormSheetState extends State<VendorFormSheet> {
  late Vendor _v =
      widget.vendor ??
      Vendor(
        id: const Uuid().v4(),
        name: widget.initialName,
        kind: VendorKind.lab,
        defaultCategoryId: widget.defaultCategoryFor(VendorKind.lab),
      );
  late final TextEditingController _name = TextEditingController(text: _v.name);
  late final TextEditingController _phone = TextEditingController(text: _v.phone);
  late final TextEditingController _phone2 = TextEditingController(text: _v.phone2);
  late final TextEditingController _address = TextEditingController(text: _v.address);
  late final TextEditingController _taxNo = TextEditingController(text: _v.taxNo);
  late final TextEditingController _notes = TextEditingController(text: _v.notes);

  /// The person chose the item by hand: a change of kind no longer moves it.
  late bool _categoryTouched = widget.vendor != null;
  bool _busy = false;
  String? _failureKey;

  bool get _isNew => widget.vendor == null;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _phone2.dispose();
    _address.dispose();
    _taxNo.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _setKind(VendorKind k) => setState(() {
    _v = _v.copyWith(
      kind: k,
      defaultCategoryId: _categoryTouched ? null : () => widget.defaultCategoryFor(k),
    );
  });

  Future<void> _save() async {
    final Vendor v = _v.copyWith(
      name: _name.text.trim(),
      phone: _phone.text.trim(),
      phone2: _phone2.text.trim(),
      address: _address.text.trim(),
      taxNo: _taxNo.text.trim(),
      notes: _notes.text.trim(),
    );
    setState(() {
      _busy = true;
      _failureKey = null;
    });
    final Failure? f = await widget.save(v);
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
    AppToast.show(context, message: VendorStrings.saved.tr(), tone: AppTone.success);
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final bool named = _name.text.trim().isNotEmpty;
    final List<ExpenseCategory> items = <ExpenseCategory>[
      for (final ExpenseCategory c in widget.categories)
        if (c.isActive || c.id == _v.defaultCategoryId) c,
    ];
    final Map<String, ExpenseCategory> byId = <String, ExpenseCategory>{
      for (final ExpenseCategory c in items) c.id: c,
    };
    return AppSideSheet(
      title: (_isNew ? VendorStrings.formTitleNew : VendorStrings.formTitleEdit).tr(),
      closeTooltip: VendorStrings.formClose.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          AppButton(
            key: const ValueKey<String>('vendor_form_save'),
            label: VendorStrings.formSave.tr(),
            isLoading: _busy,
            disabledReason: VendorStrings.formWhyName.tr(),
            onPressed: named && !_busy ? _save : null,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          AppTextField(
            key: const ValueKey<String>('vendor_form_name'),
            controller: _name,
            label: VendorStrings.formName.tr(),
            help: VendorStrings.formNameHelp.tr(),
            maxLength: Vendor.maxName,
            autofocus: _isNew,
            textInputAction: TextInputAction.next,
            onChanged: (_) => setState(() {}),
          ),
          AppSegmented<VendorKind>(
            key: const ValueKey<String>('vendor_form_kind'),
            label: VendorStrings.formKind.tr(),
            help: VendorStrings.formKindHelp.tr(),
            segments: <AppSegment<VendorKind>>[
              for (final VendorKind k in VendorKind.values)
                AppSegment<VendorKind>(value: k, label: VendorWords.kind(k)),
            ],
            value: _v.kind,
            onChanged: _setKind,
          ),
          AppTextField(
            key: const ValueKey<String>('vendor_form_phone'),
            controller: _phone,
            label: VendorStrings.formPhone.tr(),
            help: VendorStrings.formPhoneHelp.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            maxLength: Vendor.maxPhone,
            ltr: true,
            textInputAction: TextInputAction.next,
          ),
          AppTextField(
            key: const ValueKey<String>('vendor_form_phone2'),
            controller: _phone2,
            label: VendorStrings.formPhone2.tr(),
            help: VendorStrings.formPhoneHelp.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            maxLength: Vendor.maxPhone,
            ltr: true,
            textInputAction: TextInputAction.next,
          ),
          AppSelect<String>(
            key: const ValueKey<String>('vendor_form_category'),
            items: <String>['', ...byId.keys],
            labelOf: (String id) =>
                id.isEmpty ? VendorStrings.formCategoryNone.tr() : byId[id]!.name(lang),
            value: byId.containsKey(_v.defaultCategoryId) ? _v.defaultCategoryId : '',
            placeholder: VendorStrings.formCategoryNone.tr(),
            label: VendorStrings.formCategory.tr(),
            help: VendorStrings.formCategoryHelp.tr(),
            onChanged: (String id) => setState(() {
              _categoryTouched = true;
              _v = _v.copyWith(defaultCategoryId: () => id.isEmpty ? null : id);
            }),
          ),
          AppTextField(
            key: const ValueKey<String>('vendor_form_address'),
            controller: _address,
            label: VendorStrings.formAddress.tr(),
            help: VendorStrings.formAddressHelp.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            maxLength: Vendor.maxAddress,
          ),
          AppTextField(
            key: const ValueKey<String>('vendor_form_tax_no'),
            controller: _taxNo,
            label: VendorStrings.formTaxNo.tr(),
            help: VendorStrings.formTaxNoHelp.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            maxLength: Vendor.maxTaxNo,
            ltr: true,
          ),
          AppTextField(
            key: const ValueKey<String>('vendor_form_notes'),
            controller: _notes,
            kind: AppTextFieldKind.multiline,
            label: VendorStrings.formNotes.tr(),
            help: VendorStrings.formNotesHelp.tr(),
            optionalTag: VendorStrings.formOptional.tr(),
            maxLength: Vendor.maxNotes,
          ),
          if (!_isNew)
            AppCheckbox(
              key: const ValueKey<String>('vendor_form_active'),
              value: _v.isActive,
              label: VendorStrings.formActive.tr(),
              help: VendorStrings.formActiveHelp.tr(),
              onChanged: (bool v) => setState(() => _v = _v.copyWith(isActive: v)),
            ),
          if (_failureKey != null)
            Text(
              _failureKey!.tr(),
              key: const ValueKey<String>('vendor_form_failure'),
              style: context.type.body.copyWith(color: context.colors.danger),
            ),
        ],
      ),
    );
  }
}
