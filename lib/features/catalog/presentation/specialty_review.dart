import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/presentation/manager/specialty_setup_cubit.dart';

/// The inline review under the tiles: Services and Diagnoses tabs, one group per ticked specialty.
/// Each row can be unticked (turned off, kept) or renamed, and each group has "+ Add".
class SpecialtyReview extends StatefulWidget {
  const SpecialtyReview({
    required this.state,
    required this.onToggle,
    required this.onRename,
    required this.onAdd,
    this.reviewMode = false,
    super.key,
  });

  final SpecialtySetupState state;
  final void Function(ExistingItem item, bool active) onToggle;
  final void Function(ExistingItem item) onRename;
  final void Function(ExistingDepartment department, PresetItemKind kind) onAdd;

  /// The guide was finished: every group starts closed.
  final bool reviewMode;

  @override
  State<SpecialtyReview> createState() => _SpecialtyReviewState();
}

class _SpecialtyReviewState extends State<SpecialtyReview> {
  PresetItemKind _tab = PresetItemKind.service;
  final Set<String> _open = <String>{};
  int _seenSeq = -1;

  void _openLastTicked() {
    if (widget.state.changeSeq == _seenSeq) {
      return;
    }
    _seenSeq = widget.state.changeSeq;
    for (final ExistingDepartment d in widget.state.ticked) {
      if (widget.state.isLastTicked(d)) {
        _open.add(d.id);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    if (!widget.reviewMode && widget.state.ticked.length == 1) {
      _open.add(widget.state.ticked.single.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    _openLastTicked();
    final List<ExistingDepartment> ticked = widget.state.ticked;
    return AppSection(
      key: const ValueKey<String>('specialty_review'),
      title: CatalogStrings.specialtyReviewTitle.tr(),
      description: CatalogStrings.specialtyReviewHint.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          AppTabs<PresetItemKind>(
            key: const ValueKey<String>('specialty_review_tabs'),
            value: _tab,
            onChanged: (PresetItemKind k) => setState(() => _tab = k),
            tabs: <AppTab<PresetItemKind>>[
              AppTab<PresetItemKind>(
                value: PresetItemKind.service,
                label: CatalogStrings.specialtyTabServices.tr(),
              ),
              AppTab<PresetItemKind>(
                value: PresetItemKind.diagnosis,
                label: CatalogStrings.specialtyTabDiagnoses.tr(),
              ),
            ],
          ),
          for (final ExistingDepartment d in ticked) _group(context, d),
        ],
      ),
    );
  }

  Widget _group(BuildContext context, ExistingDepartment d) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final List<ExistingItem> items = widget.state.itemsOf(d.id, _tab);
    final int on = items.where((ExistingItem i) => i.isActive).length;
    final bool open = _open.contains(d.id);
    final String countKey = _tab == PresetItemKind.service
        ? CatalogStrings.specialtyGroupServices
        : CatalogStrings.specialtyGroupDiagnoses;
    return Column(
      key: ValueKey<String>('specialty_group_${d.id}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppListTile(
          key: ValueKey<String>('specialty_group_toggle_${d.id}'),
          title: d.displayName(lang),
          description: countKey.counted(items.length, args: <String>['$on', '${items.length}']),
          trailing: Icon(
            open ? AppIcons.chevronUp : AppIcons.chevronDown,
            size: AppSizes.iconDesktop,
            color: c.textMuted,
          ),
          onPressed: () => setState(() => open ? _open.remove(d.id) : _open.add(d.id)),
        ),
        if (open) ...<Widget>[
          for (final ExistingItem i in items)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSizes.s12),
              child: Row(
                key: ValueKey<String>('specialty_item_${i.id}'),
                children: <Widget>[
                  Expanded(
                    child: AppCheckbox(
                      value: i.isActive,
                      label: i.displayName(lang),
                      onChanged: (bool v) => widget.onToggle(i, v),
                    ),
                  ),
                  AppIconButton(
                    key: ValueKey<String>('specialty_rename_${i.id}'),
                    icon: AppIcons.edit,
                    tooltip: CatalogStrings.specialtyRename.tr(),
                    onPressed: () => widget.onRename(i),
                  ),
                ],
              ),
            ),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSizes.s12),
              child: Text(
                CatalogStrings.specialtyGroupEmpty.tr(),
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: ValueKey<String>('specialty_add_${_tab.value}_${d.id}'),
              label:
                  (_tab == PresetItemKind.service
                          ? CatalogStrings.specialtyAddService
                          : CatalogStrings.specialtyAddDiagnosis)
                      .tr(),
              icon: AppIcons.add,
              variant: AppButtonVariant.ghost,
              onPressed: () => widget.onAdd(d, _tab),
            ),
          ),
        ],
      ],
    );
  }
}
