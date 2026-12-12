import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/expenses/domain/expense_entities.dart';
import 'package:synapse/features/expenses/presentation/manager/expense_settings_cubit.dart';

/// The clinic's expense items (specs/014 US2): drag to reorder, rename in Arabic and English, "Reception
/// may use", and on/off. Nothing is ever deleted. Read-only without `expenses.manage`.
class CategoriesSection extends StatelessWidget {
  const CategoriesSection({required this.canManage, super.key});

  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final ExpenseSettingsCubit cubit = context.read<ExpenseSettingsCubit>();
    final String lang = context.locale.languageCode;
    return BlocBuilder<ExpenseSettingsCubit, ExpenseSettingsState>(
      buildWhen: (ExpenseSettingsState a, ExpenseSettingsState b) => a.categories != b.categories,
      builder: (BuildContext context, ExpenseSettingsState s) => AppSection(
        title: ExpenseStrings.settingsCategories.tr(),
        help: ExpenseStrings.settingsCategoriesHelp.tr(),
        description: ExpenseStrings.settingsCategoriesDesc.tr(),
        action: canManage
            ? AppButton(
                key: const ValueKey<String>('expense_category_add'),
                label: ExpenseStrings.settingsAddCategory.tr(),
                icon: AppIcons.add,
                variant: AppButtonVariant.soft,
                onPressed: () => unawaited(_add(context, cubit)),
              )
            : null,
        child: s.categories.isEmpty
            ? Text(
                ExpenseStrings.settingsEmpty.tr(),
                style: context.type.body.copyWith(color: context.colors.textMuted),
              )
            : ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                buildDefaultDragHandles: false,
                itemCount: s.categories.length,
                onReorderItem: (int from, int to) => unawaited(cubit.move(from, to)),
                itemBuilder: (BuildContext context, int i) => _Row(
                  key: ValueKey<String>('expense_category_${s.categories[i].id}'),
                  index: i,
                  category: s.categories[i],
                  lang: lang,
                  canManage: canManage,
                ),
              ),
      ),
    );
  }

  static Future<void> _add(BuildContext context, ExpenseSettingsCubit cubit) async {
    final ({String ar, String en})? names = await askCategoryNames(
      context,
      title: ExpenseStrings.settingsNewCategory.tr(),
    );
    if (names != null) {
      await cubit.addCategory(nameAr: names.ar, nameEn: names.en);
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.index,
    required this.category,
    required this.lang,
    required this.canManage,
    super.key,
  });

  final int index;
  final ExpenseCategory category;
  final String lang;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final ExpenseSettingsCubit cubit = context.read<ExpenseSettingsCubit>();
    final AppColors c = context.colors;
    final ExpenseCategory x = category;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.s4),
      child: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          if (canManage)
            ReorderableDragStartListener(
              index: index,
              child: Tooltip(
                message: ExpenseStrings.settingsDrag.tr(),
                child: MouseRegion(
                  cursor: SystemMouseCursors.grab,
                  child: Padding(
                    padding: const EdgeInsets.all(AppSizes.s4),
                    child: Icon(AppIcons.dragHandle, size: 18, color: c.textMuted),
                  ),
                ),
              ),
            ),
          Expanded(
            child: Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                Flexible(
                  child: Text(
                    x.name(lang),
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyStrong.copyWith(
                      color: x.isActive ? c.textPrimary : c.textMuted,
                    ),
                  ),
                ),
                if (!x.isActive)
                  AppStatusChip(label: ExpenseStrings.settingsOff.tr(), tone: AppTone.neutral),
              ],
            ),
          ),
          // Who the item is charged to: only a "doctor" item lets an expense name a doctor.
          SizedBox(
            width: 170,
            child: canManage
                ? AppSelect<ExpenseScope>(
                    key: ValueKey<String>('expense_category_scope_${x.id}'),
                    items: ExpenseScope.values,
                    labelOf: _scopeLabel,
                    value: x.scope,
                    placeholder: _scopeLabel(x.scope),
                    help: VendorStrings.settingsScopeHelp.tr(),
                    onChanged: (ExpenseScope v) {
                      if (v != x.scope) {
                        unawaited(cubit.saveCategory(x.copyWith(scope: v)));
                      }
                    },
                  )
                : AppStatusChip(label: _scopeLabel(x.scope), tone: AppTone.neutral),
          ),
          SizedBox(
            width: 200,
            child: AppCheckbox(
              key: ValueKey<String>('expense_category_desk_${x.id}'),
              value: x.desk,
              label: ExpenseStrings.settingsDesk.tr(),
              help: ExpenseStrings.settingsDeskHelp.tr(),
              onChanged: canManage
                  ? (bool v) => unawaited(cubit.saveCategory(x.copyWith(desk: v)))
                  : null,
            ),
          ),
          SizedBox(
            width: 140,
            child: AppCheckbox(
              key: ValueKey<String>('expense_category_on_${x.id}'),
              value: x.isActive,
              label: ExpenseStrings.settingsOn.tr(),
              help: ExpenseStrings.settingsOnHelp.tr(),
              onChanged: canManage
                  ? (bool v) => unawaited(cubit.saveCategory(x.copyWith(isActive: v)))
                  : null,
            ),
          ),
          if (canManage)
            AppButton(
              key: ValueKey<String>('expense_category_rename_${x.id}'),
              label: ExpenseStrings.settingsRename.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () async {
                final ({String ar, String en})? n = await askCategoryNames(
                  context,
                  title: ExpenseStrings.settingsRename.tr(),
                  ar: x.nameAr,
                  en: x.nameEn,
                );
                if (n != null) {
                  await cubit.saveCategory(x.copyWith(nameAr: n.ar, nameEn: n.en));
                }
              },
            ),
        ],
      ),
    );
  }
}

/// Asks for an item's Arabic and English names (each up to 40 letters, at least one written).
Future<({String ar, String en})?> askCategoryNames(
  BuildContext context, {
  required String title,
  String ar = '',
  String en = '',
}) => showDialog<({String ar, String en})>(
  context: context,
  barrierColor: context.colors.scrim,
  builder: (BuildContext _) => _NamesDialog(title: title, ar: ar, en: en),
);

class _NamesDialog extends StatefulWidget {
  const _NamesDialog({required this.title, required this.ar, required this.en});

  final String title;
  final String ar;
  final String en;

  @override
  State<_NamesDialog> createState() => _NamesDialogState();
}

class _NamesDialogState extends State<_NamesDialog> {
  late final TextEditingController _ar = TextEditingController(text: widget.ar);
  late final TextEditingController _en = TextEditingController(text: widget.en);

  @override
  void initState() {
    super.initState();
    _ar.addListener(_changed);
    _en.addListener(_changed);
  }

  void _changed() => setState(() {});

  @override
  void dispose() {
    _ar.dispose();
    _en.dispose();
    super.dispose();
  }

  bool get _ok {
    final String a = _ar.text.trim();
    final String e = _en.text.trim();
    return (a.isNotEmpty || e.isNotEmpty) && a.length <= 40 && e.length <= 40;
  }

  void _save() {
    if (_ok) {
      Navigator.of(context).pop((ar: _ar.text.trim(), en: _en.text.trim()));
    }
  }

  @override
  Widget build(BuildContext context) => AppDialog(
    title: widget.title,
    body: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppTextField(
          key: const ValueKey<String>('expense_category_name_ar'),
          controller: _ar,
          label: ExpenseStrings.settingsNameAr.tr(),
          help: ExpenseStrings.settingsNameHelp.tr(),
          maxLength: 40,
          autofocus: true,
          textInputAction: TextInputAction.next,
        ),
        AppTextField(
          key: const ValueKey<String>('expense_category_name_en'),
          controller: _en,
          label: ExpenseStrings.settingsNameEn.tr(),
          help: ExpenseStrings.settingsNameHelp.tr(),
          maxLength: 40,
          ltr: true,
          onSubmitted: (_) => _save(),
        ),
      ],
    ),
    actions: <Widget>[
      AppButton(
        label: CommonStrings.cancel.tr(),
        variant: AppButtonVariant.ghost,
        onPressed: () => Navigator.of(context).pop(),
      ),
      AppButton(
        key: const ValueKey<String>('expense_category_name_save'),
        label: ExpenseStrings.settingsSaveName.tr(),
        disabledReason: ExpenseStrings.errCategoryName.tr(),
        onPressed: _ok ? _save : null,
      ),
    ],
  );
}

String _scopeLabel(ExpenseScope s) => switch (s) {
  ExpenseScope.clinic => VendorStrings.scopeClinic.tr(),
  ExpenseScope.branch => VendorStrings.scopeBranch.tr(),
  ExpenseScope.doctor => VendorStrings.scopeDoctor.tr(),
};
