import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/setup_branches_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/phone_country_button.dart';
import 'package:synapse/features/setup/domain/branch_entities.dart';
import 'package:synapse/features/setup/domain/rules/branch_rules.dart';
import 'package:synapse/features/setup/presentation/manager/branches_cubit.dart';

/// The plain message of a branch change that did not go through.
String branchFailureText(Failure f) {
  if (f is NeedsInternetFailure) {
    return SetupBranchesStrings.needsInternet.tr();
  }
  if (f is BranchLimitFailure && f.limit != null) {
    return trCounted(f.messageKey, <String>['${f.limit}']);
  }
  return f.messageKey.tr();
}

/// "Add branch" (no [branch]) or "Edit" (with [branch]): name, code (suggested from the name while
/// it was not typed), address and phone. A refusal or no internet keeps what was typed.
Future<void> showBranchSheet(
  BuildContext context, {
  required BranchesCubit cubit,
  required List<String> takenCodes,
  BranchInfo? branch,
}) {
  return showAppSideSheet<void>(
    context,
    builder: (BuildContext sheet) => _BranchSheet(
      cubit: cubit,
      branch: branch,
      takenCodes: takenCodes,
      onDone: () {
        Navigator.of(sheet).pop();
        AppToast.show(context, message: SetupBranchesStrings.saved.tr(), tone: AppTone.success);
      },
      onClose: () => Navigator.of(sheet).pop(),
    ),
  );
}

class _BranchSheet extends StatefulWidget {
  const _BranchSheet({
    required this.cubit,
    required this.branch,
    required this.takenCodes,
    required this.onDone,
    required this.onClose,
  });

  final BranchesCubit cubit;
  final BranchInfo? branch;
  final List<String> takenCodes;
  final VoidCallback onDone;
  final VoidCallback onClose;

  @override
  State<_BranchSheet> createState() => _BranchSheetState();
}

class _BranchSheetState extends State<_BranchSheet> {
  late final TextEditingController _name = TextEditingController(text: widget.branch?.name);
  late final TextEditingController _code = TextEditingController(text: widget.branch?.code);
  late final TextEditingController _address = TextEditingController(text: widget.branch?.address);
  late final TextEditingController _phone = TextEditingController(text: widget.branch?.phone);

  /// The phone field's default country for this branch (review A item 1); '' = the clinic's country.
  late String _country = widget.branch?.country ?? '';

  /// The code follows the name until the owner types one (only for a new branch).
  late bool _codeTyped = widget.branch != null;
  bool _busy = false;
  Failure? _failure;

  bool get _locked => !BranchRules.canChangeCode(widget.branch?.codeLockedAt);

  List<String> get _others =>
      widget.takenCodes.where((String c) => c != widget.branch?.code).toList(growable: false);

  @override
  void initState() {
    super.initState();
    if (widget.branch == null) {
      _code.text = BranchRules.suggestCode('', _others);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _onName(String name) {
    if (!_codeTyped) {
      _code.text = BranchRules.suggestCode(name, _others);
    }
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    final BranchInfo? b = widget.branch;
    final Failure? f = await widget.cubit.manage(
      ManageBranchParams(
        action: b == null ? BranchAction.add : BranchAction.edit,
        branchId: b?.id,
        name: _name.text,
        code: _code.text.trim().toUpperCase(),
        address: _address.text,
        phone: _phone.text,
        country: _country,
      ),
    );
    if (!mounted) {
      return;
    }
    if (f == null) {
      widget.onDone();
      return;
    }
    setState(() {
      _busy = false;
      _failure = f;
    });
  }

  String? _fieldError(String field) {
    final Failure? f = _failure;
    return f is ValidationFailure && f.field == field ? f.messageKey.tr() : null;
  }

  @override
  Widget build(BuildContext context) {
    final Failure? f = _failure;
    return AppSideSheet(
      title:
          (widget.branch == null ? SetupBranchesStrings.addTitle : SetupBranchesStrings.editTitle)
              .tr(),
      closeTooltip: SetupBranchesStrings.close.tr(),
      onCloseRequested: widget.onClose,
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: <Widget>[
          AppButton(
            key: const ValueKey<String>('branch_save'),
            label: SetupBranchesStrings.save.tr(),
            isLoading: _busy,
            onPressed: _busy || !LicenceWriteScope.canWrite(context) ? null : _save,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          if (f != null && f is! ValidationFailure)
            AppStatusChip(
              key: const ValueKey<String>('branch_notice'),
              label: branchFailureText(f),
              tone: f is NeedsInternetFailure ? AppTone.info : AppTone.danger,
              icon: AppIcons.info,
            ),
          AppTextField(
            key: const ValueKey<String>('branch_field_name'),
            controller: _name,
            label: SetupBranchesStrings.fieldName.tr(),
            hint: SetupBranchesStrings.fieldNameHint.tr(),
            maxLength: BranchRules.nameMax,
            autofocus: true,
            onChanged: _onName,
            errorText: _fieldError(BranchRules.fieldName),
          ),
          AppTextField(
            key: const ValueKey<String>('branch_field_code'),
            controller: _code,
            label: SetupBranchesStrings.fieldCode.tr(),
            hint: (_locked ? SetupBranchesStrings.lockedHint : SetupBranchesStrings.fieldCodeHint)
                .tr(),
            prefixIcon: _locked ? AppIcons.lock : null,
            enabled: !_locked,
            ltr: true,
            maxLength: 4,
            onChanged: (_) => _codeTyped = true,
            errorText: _fieldError(BranchRules.fieldCode),
          ),
          AppTextField(
            key: const ValueKey<String>('branch_field_phone'),
            controller: _phone,
            label: SetupBranchesStrings.fieldPhone.tr(),
            kind: AppTextFieldKind.phone,
            optionalTag: SetupBranchesStrings.optional.tr(),
            ltr: true,
            errorText: _fieldError(BranchRules.fieldPhone),
          ),
          AppSelect<String>(
            key: const ValueKey<String>('branch_field_country'),
            items: <String>['', for (final (String iso, _) in PhoneCountryButton.allRegions) iso],
            labelOf: (String iso) => iso.isEmpty
                ? SetupBranchesStrings.countryClinic.tr()
                : PhoneCountryButton.countryLabel(iso),
            value: _country,
            placeholder: SetupBranchesStrings.countryClinic.tr(),
            label: SetupBranchesStrings.fieldCountry.tr(),
            description: SetupBranchesStrings.fieldCountryDesc.tr(),
            onChanged: (String iso) => setState(() => _country = iso),
          ),
          AppTextField(
            key: const ValueKey<String>('branch_field_address'),
            controller: _address,
            label: SetupBranchesStrings.fieldAddress.tr(),
            kind: AppTextFieldKind.multiline,
            optionalTag: SetupBranchesStrings.optional.tr(),
            maxLength: BranchRules.addressMax,
            errorText: _fieldError(BranchRules.fieldAddress),
          ),
        ],
      ),
    );
  }
}
