import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';

/// "What was it for?": the reception's chips (most used first), the chosen one when it came from the
/// full list, and "Other…" which opens every active category.
///
/// With [onAdd] (owner or `expenses.categories`, review C item 18): a «+» chip adds a new item (a name
/// that already exists is offered instead), and the pencil switches the chips to edit mode, where
/// tapping one renames it or takes it off the quick choices (it is never deleted).
class CategoryChips extends StatefulWidget {
  const CategoryChips({
    required this.desk,
    required this.all,
    required this.selectedId,
    required this.onPick,
    this.onAdd,
    this.onSave,
    this.sameName,
    super.key,
  });

  final List<ExpenseCategory> desk;
  final List<ExpenseCategory> all;
  final String? selectedId;
  final ValueChanged<String> onPick;
  final Future<bool> Function(String nameAr, String nameEn)? onAdd;
  final Future<bool> Function(ExpenseCategory c)? onSave;
  final ExpenseCategory? Function(String name)? sameName;

  @override
  State<CategoryChips> createState() => _CategoryChipsState();
}

class _CategoryChipsState extends State<CategoryChips> {
  bool _editing = false;

  List<ExpenseCategory> get desk => widget.desk;
  List<ExpenseCategory> get all => widget.all;
  String? get selectedId => widget.selectedId;
  ValueChanged<String> get onPick => widget.onPick;

  /// New item, or [c] renamed / taken off the chips. Returns after the save.
  Future<void> _edit(BuildContext context, {ExpenseCategory? c}) async {
    final TextEditingController ar = TextEditingController(text: c?.nameAr ?? '');
    final TextEditingController en = TextEditingController(text: c?.nameEn ?? '');
    final String? action = await showAppDialog<String>(
      context,
      builder: (BuildContext d) => AppDialog(
        title: (c == null ? ExpenseStrings.quickAddChip : ExpenseStrings.settingsRename).tr(),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppTextField(
              controller: ar,
              label: ExpenseStrings.settingsNameAr.tr(),
              help: ExpenseStrings.settingsNameHelp.tr(),
              autofocus: true,
            ),
            AppTextField(controller: en, label: ExpenseStrings.settingsNameEn.tr(), ltr: true),
          ],
        ),
        actions: <Widget>[
          if (c != null)
            AppButton(
              label: ExpenseStrings.quickRemoveChip.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(d).pop('hide'),
            ),
          AppButton(
            label: BillingStrings.closeSheet.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(d).pop(),
          ),
          AppButton(label: CommonStrings.save.tr(), onPressed: () => Navigator.of(d).pop('save')),
        ],
      ),
    );
    final String a = ar.text.trim();
    final String e = en.text.trim();
    ar.dispose();
    en.dispose();
    if (action == 'hide' && c != null) {
      await widget.onSave?.call(c.copyWith(desk: false));
      return;
    }
    if (action != 'save' || (a.isEmpty && e.isEmpty) || a.length > 40 || e.length > 40) {
      return;
    }
    if (c != null) {
      await widget.onSave?.call(c.copyWith(nameAr: a, nameEn: e));
      return;
    }
    final ExpenseCategory? same = widget.sameName?.call(a.isEmpty ? e : a);
    if (same != null && context.mounted) {
      final bool use = await showAppConfirm(
        context,
        title: ExpenseStrings.quickDuplicate.tr(
          args: <String>[same.name(context.locale.languageCode)],
        ),
        body: '',
        confirmLabel: ExpenseStrings.quickUseIt.tr(),
        cancelLabel: BillingStrings.closeSheet.tr(),
      );
      if (use) {
        if (!same.desk || !same.isActive) {
          await widget.onSave?.call(same.copyWith(desk: true, isActive: true));
        }
        onPick(same.id);
      }
      return;
    }
    await widget.onAdd?.call(a, e);
  }

  Future<void> _other(BuildContext context, String lang) async {
    final String? id = await showAppDialog<String>(
      context,
      builder: (BuildContext dialogContext) => AppDialog(
        title: ExpenseStrings.quickOtherTitle.tr(),
        body: Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final ExpenseCategory c in all)
              AppChip(
                key: ValueKey<String>('expense_cat_all_${c.id}'),
                label: c.name(lang),
                selected: c.id == selectedId,
                onPressed: () => Navigator.of(dialogContext).pop(c.id),
              ),
          ],
        ),
        actions: <Widget>[
          AppButton(
            label: BillingStrings.closeSheet.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    );
    if (id != null) {
      onPick(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    ExpenseCategory? picked;
    for (final ExpenseCategory e in all) {
      if (e.id == selectedId && !desk.contains(e)) {
        picked = e;
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Row(
          spacing: AppSizes.s4,
          children: <Widget>[
            Text(
              ExpenseStrings.quickWhatFor.tr(),
              style: context.type.label.copyWith(color: c.textPrimary),
            ),
            AppInfoTip(
              body:
                  (widget.onAdd == null
                          ? ExpenseStrings.quickWhatForHelp
                          : ExpenseStrings.quickChipHelp)
                      .tr(),
            ),
          ],
        ),
        Wrap(
          key: const ValueKey<String>('quick_expense_categories'),
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final ExpenseCategory e in <ExpenseCategory>[...desk, ?picked])
              AppChip(
                key: ValueKey<String>('expense_cat_${e.id}'),
                label: e.name(lang),
                icon: _editing ? AppIcons.edit : null,
                selected: !_editing && e.id == selectedId,
                onPressed: () => _editing ? _edit(context, c: e) : onPick(e.id),
              ),
            if (all.isNotEmpty && !_editing)
              AppChip(
                key: const ValueKey<String>('expense_cat_other'),
                label: ExpenseStrings.quickOther.tr(),
                onPressed: () => _other(context, lang),
              ),
            if (widget.onAdd != null && !_editing)
              AppChip(
                key: const ValueKey<String>('expense_cat_add'),
                label: ExpenseStrings.quickAddChip.tr(),
                icon: AppIcons.add,
                onPressed: () => _edit(context),
              ),
            if (widget.onSave != null && desk.isNotEmpty)
              AppChip(
                key: const ValueKey<String>('expense_cat_edit'),
                label: (_editing ? ExpenseStrings.quickEditDone : ExpenseStrings.quickEditChips)
                    .tr(),
                icon: _editing ? AppIcons.check : AppIcons.edit,
                selected: _editing,
                onPressed: () => setState(() => _editing = !_editing),
              ),
          ],
        ),
      ],
    );
  }
}
