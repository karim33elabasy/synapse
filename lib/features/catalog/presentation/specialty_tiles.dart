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
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/catalog/domain/entities/preset.dart';
import 'package:synapse/features/catalog/domain/entities/preset_plan.dart';
import 'package:synapse/features/catalog/presentation/manager/specialty_setup_cubit.dart';

/// The specialty tiles: one per preset specialty with "12 services · 30 diagnoses", one per
/// specialty the clinic named itself, and "Other" (asks for the name).
class SpecialtyTiles extends StatelessWidget {
  const SpecialtyTiles({
    required this.state,
    required this.onTick,
    required this.onUntick,
    required this.onTurnOn,
    required this.onOther,
    super.key,
  });

  final SpecialtySetupState state;

  /// A preset specialty key.
  final ValueChanged<String> onTick;

  /// A department id.
  final ValueChanged<String> onUntick;

  /// A department the clinic named itself, ticked again.
  final ValueChanged<String> onTurnOn;
  final ValueChanged<PresetSpecialty> onOther;

  static const double _tileWidth = 248;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final List<PresetSpecialty> all = state.preset?.specialties ?? const <PresetSpecialty>[];
    final bool waiting = state.busy != null;
    return Wrap(
      spacing: AppSizes.s12,
      runSpacing: AppSizes.s12,
      children: <Widget>[
        for (final PresetSpecialty s in all)
          if (!s.typedName) _presetTile(context, s, lang, waiting),
        for (final ExistingDepartment d in state.ownDepartments)
          _Tile(
            key: ValueKey<String>('specialty_own_${d.id}'),
            label: d.displayName(lang),
            counts: _counts(
              state.itemsOf(d.id, PresetItemKind.service).length,
              state.itemsOf(d.id, PresetItemKind.diagnosis).length,
            ),
            value: state.isTicked(d),
            onChanged: waiting ? null : (bool on) => on ? onTurnOn(d.id) : onUntick(d.id),
          ),
        for (final PresetSpecialty s in all)
          if (s.typedName)
            SizedBox(
              width: _tileWidth,
              child: AppCard(
                padding: const EdgeInsets.all(AppSizes.s12),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    key: ValueKey<String>('specialty_${s.key}'),
                    label: s.name(lang),
                    icon: AppIcons.add,
                    variant: AppButtonVariant.ghost,
                    onPressed: waiting ? null : () => onOther(s),
                  ),
                ),
              ),
            ),
      ],
    );
  }

  Widget _presetTile(BuildContext context, PresetSpecialty s, String lang, bool waiting) {
    final ExistingDepartment? dept = state.departmentOf(s);
    final bool ticked = dept != null && state.isTicked(dept);
    return _Tile(
      key: ValueKey<String>('specialty_${s.key}'),
      label: s.name(lang),
      counts: _counts(s.services.length, s.diagnoses.length),
      value: ticked,
      onChanged: waiting
          ? null
          : (bool on) => on || dept == null ? onTick(s.key) : onUntick(dept.id),
    );
  }

  static String _counts(int services, int diagnoses) =>
      CatalogStrings.specialtyCounts.counted(services, args: <String>['$services', '$diagnoses']);
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.label,
    required this.counts,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final String counts;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return SizedBox(
      width: SpecialtyTiles._tileWidth,
      child: AppCard(
        padding: const EdgeInsets.all(AppSizes.s12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s4,
          children: <Widget>[
            AppCheckbox(value: value, label: label, onChanged: onChanged),
            Padding(
              padding: const EdgeInsetsDirectional.only(start: AppSizes.s24 + AppSizes.s2),
              child: Text(counts, style: context.type.caption.copyWith(color: c.textMuted)),
            ),
          ],
        ),
      ),
    );
  }
}
