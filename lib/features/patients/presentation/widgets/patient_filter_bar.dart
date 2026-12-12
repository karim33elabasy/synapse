import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/ready_list.dart';
import 'package:synapse/features/patients/presentation/manager/patient_views_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patients_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/filter_touch_chip.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_filter_labels.dart';

/// One-tap saved views above the list: the built-in "Leads" (specs/016 T033) while there are leads,
/// then the views saved on this PC. The one in use is shown selected.
class SavedViewsRow extends StatelessWidget {
  const SavedViewsRow({required this.filter, required this.sort, super.key});

  final PatientFilter filter;
  final PatientSort sort;

  @override
  Widget build(BuildContext context) {
    final PatientViewsState s = context.watch<PatientViewsCubit>().state;
    final List<SavedPatientView> views = s.views;
    final bool leads = s.leadCount > 0 || filter == PatientFilter.leads;
    final ReadyList? current = ReadyList.of(filter, sort);
    final List<ReadyList> ready = <ReadyList>[
      for (final ReadyList r in ReadyList.values)
        if ((s.readyCounts[r] ?? 0) > 0 || r == current) r,
    ];
    if (views.isEmpty && !leads && ready.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      child: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        children: <Widget>[
          if (leads)
            FilterTouchChip(
              key: const ValueKey<String>('saved_view_leads'),
              label: PatientsStrings.viewLeads.tr(),
              icon: AppIcons.chat,
              selected: filter == PatientFilter.leads,
              onPressed: () => context.read<WatchPatientsCubit>().applyFilter(
                filter == PatientFilter.leads ? PatientFilter.none : PatientFilter.leads,
                sort: sort,
              ),
            ),
          // Ready lists (specs/016 T041): built in, with how many people each holds.
          for (final ReadyList r in ready)
            FilterTouchChip(
              key: ValueKey<String>('ready_view_${r.name}'),
              label: PatientsStrings.viewCount.tr(
                args: <String>[r.nameKey.tr(), '${s.readyCounts[r] ?? 0}'],
              ),
              icon: AppIcons.hot,
              selected: r == current,
              onPressed: () => context.read<WatchPatientsCubit>().applyFilter(
                r == current ? PatientFilter.none : r.filter,
                sort: r == current ? PatientSort.recent : r.sort,
              ),
            ),
          for (final SavedPatientView v in views)
            FilterTouchChip(
              key: ValueKey<String>('saved_view_${v.id}'),
              label: v.name,
              icon: AppIcons.savedView,
              selected: v.filter == filter && v.sort == sort,
              onPressed: () =>
                  context.read<WatchPatientsCubit>().applyFilter(v.filter, sort: v.sort),
            ),
        ],
      ),
    );
  }
}

/// The filters in use as removable chips, the number of matches, "Clear all" and "Save view".
class ActiveFiltersBar extends StatelessWidget {
  const ActiveFiltersBar({required this.state, super.key});

  final SuccessWatchPatientsState state;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final WatchPatientsCubit cubit = context.read<WatchPatientsCubit>();
    final PatientFilterOptions? options = context.watch<PatientViewsCubit>().state.options;
    final List<ActiveFilterChip> chips = activeFilterChips(state.filter, options, lang);
    final int? total = state.total;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      child: Wrap(
        spacing: AppSizes.s8,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          if (total != null)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: AppSizes.s8),
              child: Text(
                PatientsStrings.filterResultCount.counted(total),
                key: const ValueKey<String>('patients_count'),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
            ),
          for (final ActiveFilterChip chip in chips)
            FilterTouchChip(
              key: ValueKey<String>('active_${chip.id}'),
              label: chip.label,
              removeTooltip: PatientsStrings.filterRemove.tr(),
              onRemove: () => cubit.applyFilter(chip.without),
            ),
          if (chips.isNotEmpty)
            AppButton(
              key: const ValueKey<String>('filters_clear_all'),
              label: PatientsStrings.filterClearAll.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: cubit.clearFilter,
            ),
          AppButton(
            key: const ValueKey<String>('filters_save_view'),
            label: PatientsStrings.saveView.tr(),
            icon: AppIcons.savedView,
            variant: AppButtonVariant.soft,
            onPressed: () => _saveView(context, state.filter, state.sort),
          ),
        ],
      ),
    );
  }
}

Future<void> _saveView(BuildContext context, PatientFilter filter, PatientSort sort) async {
  final PatientViewsCubit views = context.read<PatientViewsCubit>();
  final bool? saved = await showDialog<bool>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _SaveViewDialog(views: views, filter: filter, sort: sort),
  );
  if (saved == true && context.mounted) {
    AppToast.show(context, message: PatientsStrings.viewSaved.tr());
  }
}

class _SaveViewDialog extends StatefulWidget {
  const _SaveViewDialog({required this.views, required this.filter, required this.sort});

  final PatientViewsCubit views;
  final PatientFilter filter;
  final PatientSort sort;

  @override
  State<_SaveViewDialog> createState() => _SaveViewDialogState();
}

class _SaveViewDialogState extends State<_SaveViewDialog> {
  final TextEditingController _name = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final String? error = await widget.views.save(_name.text, widget.filter, widget.sort);
    if (!mounted) {
      return;
    }
    if (error != null) {
      setState(() {
        _busy = false;
        _error = error.tr();
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: PatientsStrings.saveViewTitle.tr(),
      body: Padding(
        padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
        child: AppTextField(
          key: const ValueKey<String>('view_name'),
          controller: _name,
          autofocus: true,
          label: PatientsStrings.viewName.tr(),
          placeholder: PatientsStrings.viewNameHint.tr(),
          hint: PatientsStrings.filterViewsHelp.tr(),
          maxLength: PatientViewsCubit.maxName,
          errorText: _error,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _save(),
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          key: const ValueKey<String>('view_save'),
          label: CommonStrings.save.tr(),
          isLoading: _busy,
          onPressed: _busy ? null : _save,
        ),
      ],
    );
  }
}

/// "Showing 50 of 142" and "Show more" under a long filtered list.
class ShowMoreRow extends StatelessWidget {
  const ShowMoreRow({required this.shown, required this.total, super.key});

  final int shown;
  final int total;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      child: Wrap(
        spacing: AppSizes.s12,
        runSpacing: AppSizes.s8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Text(
            PatientsStrings.filterShowing.tr(args: <String>['$shown', '$total']),
            style: context.type.caption.copyWith(color: c.textMuted),
          ),
          AppButton(
            key: const ValueKey<String>('patients_show_more'),
            label: PatientsStrings.filterShowMore.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: context.read<WatchPatientsCubit>().showMore,
          ),
        ],
      ),
    );
  }
}

/// Tone for a balance: owes in red, credit in green.
AppTone balanceTone(int minor) => minor > 0
    ? AppTone.danger
    : minor < 0
    ? AppTone.success
    : AppTone.neutral;
