import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_tag_chip.dart';
import 'package:synapse/core/widgets/app_tag_picker.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/patient_filter.dart';
import 'package:synapse/features/patients/domain/entities/person_stage.dart';
import 'package:synapse/features/patients/presentation/manager/patient_views_cubit.dart';
import 'package:synapse/features/patients/presentation/widgets/filter_touch_chip.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_filter_labels.dart';
import 'package:synapse/features/patients/presentation/widgets/person_stage_chip.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/entities/tag_filter.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_labels.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_pickers.dart';

/// What the sheet hands back: the filters to apply and, for a saved view, its order.
class PatientFilterChoice {
  const PatientFilterChoice(this.filter, {this.sort});

  final PatientFilter filter;
  final PatientSort? sort;
}

/// Opens the filter sheet with [current] filled in. Null when closed without applying.
Future<PatientFilterChoice?> showPatientFilterSheet(
  BuildContext context, {
  required PatientFilter current,
  required PatientViewsCubit views,
}) {
  return showAppSideSheet<PatientFilterChoice>(
    context,
    builder: (_) => BlocProvider<PatientViewsCubit>.value(
      value: views,
      child: _PatientFilterSheet(current: current),
    ),
  );
}

class _PatientFilterSheet extends StatefulWidget {
  const _PatientFilterSheet({required this.current});

  final PatientFilter current;

  @override
  State<_PatientFilterSheet> createState() => _PatientFilterSheetState();
}

class _PatientFilterSheetState extends State<_PatientFilterSheet> {
  late PatientFilter _f = widget.current;
  late final TextEditingController _ageFrom = _num(widget.current.ageFrom);
  late final TextEditingController _ageTo = _num(widget.current.ageTo);
  late final TextEditingController _minVisits = _num(widget.current.minVisits);
  late final TextEditingController _minNoShows = _num(widget.current.minNoShows);
  late final TextEditingController _lvFrom = _date(widget.current.lastVisitFrom);
  late final TextEditingController _lvTo = _date(widget.current.lastVisitTo);
  late final TextEditingController _regFrom = _date(widget.current.registeredFrom);
  late final TextEditingController _regTo = _date(widget.current.registeredTo);
  String? _ageError;
  String? _visitsError;
  String? _noShowsError;
  PatientFilterOptions? _options;

  static const List<int> _monthChoices = <int>[1, 2, 3, 6, 9, 12, 18, 24];

  static TextEditingController _num(int? v) => TextEditingController(text: v?.toString() ?? '');

  static TextEditingController _date(DateTime? d) =>
      TextEditingController(text: d == null ? '' : DateInput.format(d));

  @override
  void initState() {
    super.initState();
    final PatientViewsCubit views = context.read<PatientViewsCubit>();
    _options = views.state.options;
    views.loadOptions().then((PatientFilterOptions o) {
      if (mounted) {
        setState(() => _options = o);
      }
    });
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _ageFrom,
      _ageTo,
      _minVisits,
      _minNoShows,
      _lvFrom,
      _lvTo,
      _regFrom,
      _regTo,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// Null for empty; -1 for not a number within [min]..[max].
  static int? _readInt(TextEditingController c, {required int min, required int max}) {
    final String t = c.text.trim();
    if (t.isEmpty) {
      return null;
    }
    final int? v = int.tryParse(t);
    return v == null || v < min || v > max ? -1 : v;
  }

  void _apply() {
    final int? from = _readInt(_ageFrom, min: 0, max: 120);
    final int? to = _readInt(_ageTo, min: 0, max: 120);
    final int? visits = _readInt(_minVisits, min: 1, max: 999);
    final int? noShows = _readInt(_minNoShows, min: 1, max: 999);
    final bool badAge = from == -1 || to == -1 || (from != null && to != null && from > to);
    setState(() {
      _ageError = badAge ? PatientsStrings.filterAgeBad.tr() : null;
      _visitsError = visits == -1 ? PatientsStrings.filterNumberBad.tr() : null;
      _noShowsError = noShows == -1 ? PatientsStrings.filterNumberBad.tr() : null;
    });
    if (badAge || visits == -1 || noShows == -1) {
      return;
    }
    DateTime? d(TextEditingController c) => DateInput.parse(c.text);
    final PatientFilter out = _f.copyWith(
      ageFrom: () => from,
      ageTo: () => to,
      includeEstimatedAge: from == null && to == null ? true : _f.includeEstimatedAge,
      minVisits: () => visits,
      minNoShows: () => noShows,
      lastVisitFrom: () => d(_lvFrom),
      lastVisitTo: () => d(_lvTo),
      registeredFrom: () => d(_regFrom),
      registeredTo: () => d(_regTo),
      owesMoreThanMinor: () => _f.money == MoneyFilter.owes ? _f.owesMoreThanMinor : null,
    );
    Navigator.of(context).pop(PatientFilterChoice(out));
  }

  void _clear() {
    for (final TextEditingController c in <TextEditingController>[
      _ageFrom,
      _ageTo,
      _minVisits,
      _minNoShows,
      _lvFrom,
      _lvTo,
      _regFrom,
      _regTo,
    ]) {
      c.clear();
    }
    setState(() {
      _f = PatientFilter.none;
      _ageError = null;
      _visitsError = null;
      _noShowsError = null;
    });
  }

  Future<void> _deleteView(SavedPatientView v) async {
    final String? error = await context.read<PatientViewsCubit>().delete(v.id);
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: (error ?? PatientsStrings.viewDeleted).tr(),
      tone: error == null ? AppTone.success : AppTone.danger,
    );
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final PatientFilterOptions o = _options ?? const PatientFilterOptions();
    return AppSideSheet(
      title: PatientsStrings.filterSheetTitle.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: Row(
        children: <Widget>[
          AppButton(
            key: const ValueKey<String>('filter_clear'),
            label: PatientsStrings.filterClearAll.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: _clear,
          ),
          const Spacer(),
          AppButton(
            key: const ValueKey<String>('filter_apply'),
            label: PatientsStrings.filterApply.tr(),
            icon: AppIcons.filter,
            onPressed: _apply,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _views(context),
          _Section(
            title: PatientsStrings.filterSecPatient.tr(),
            first: context.watch<PatientViewsCubit>().state.views.isEmpty,
          ),
          _patient(context, o, lang),
          _Section(title: PatientsStrings.filterSecVisits.tr()),
          _visits(context, o, lang),
          _Section(title: PatientsStrings.filterSecBookings.tr()),
          _bookings(context),
          _Section(title: PatientsStrings.filterSecMoney.tr()),
          _money(context, o),
        ],
      ),
    );
  }

  Widget _views(BuildContext context) {
    final List<SavedPatientView> views = context.watch<PatientViewsCubit>().state.views;
    if (views.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Section(
          title: PatientsStrings.filterSecViews.tr(),
          help: PatientsStrings.filterViewsHelp.tr(),
          first: true,
        ),
        for (final SavedPatientView v in views)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilterTouchChip(
                      key: ValueKey<String>('view_${v.id}'),
                      label: v.name,
                      icon: AppIcons.savedView,
                      onPressed: () =>
                          Navigator.of(context).pop(PatientFilterChoice(v.filter, sort: v.sort)),
                    ),
                  ),
                ),
                AppIconButton(
                  key: ValueKey<String>('view_delete_${v.id}'),
                  icon: AppIcons.close,
                  tooltip: PatientsStrings.viewDelete.tr(args: <String>[v.name]),
                  onPressed: () => _deleteView(v),
                ),
              ],
            ),
          ),
      ],
    );
  }

  /// One line of the tag filter ("Has all", "Has any", "Has none"): its tags, each removed by a
  /// tap, and "+ Tag", which opens the picker with every tag (computed ones too).
  Widget _tagPart(
    BuildContext context,
    PatientFilterOptions o,
    String lang,
    String part,
    String title,
    Set<String> ids,
  ) {
    TagEntity? tagOf(String id) {
      for (final TagEntity t in o.tags) {
        if (t.id == id) {
          return t;
        }
      }
      return null;
    }

    TagFilter withIds(Set<String> next) => switch (part) {
      'all' => _f.tags.copyWith(all: next),
      'any' => _f.tags.copyWith(any: next),
      _ => _f.tags.copyWith(none: next),
    };

    Future<void> pick() async {
      final AppTagOption? t = await showTagPickerDialog(
        context,
        title: title,
        options: TagLabels.options(o.tags, lang, forFilter: true, except: _f.tags.ids),
      );
      if (t != null && mounted) {
        setState(() => _f = _f.copyWith(tags: withIds(<String>{...ids, t.id})));
      }
    }

    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          Text(title, style: context.type.caption.copyWith(color: context.colors.textSecondary)),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              for (final String id in ids)
                FilterTouchChip(
                  key: ValueKey<String>('filter_tag_${part}_$id'),
                  label: tagOf(id) == null ? id : TagLabels.name(tagOf(id)!, lang),
                  tagIndex: tagOf(id)?.isAutomatic ?? true ? null : tagOf(id)?.colorIndex,
                  selected: true,
                  onPressed: () =>
                      setState(() => _f = _f.copyWith(tags: withIds(<String>{...ids}..remove(id)))),
                ),
              AppTagAddChip(
                key: ValueKey<String>('filter_tag_add_$part'),
                label: InboxStrings.termsTag.tr(),
                onPressed: pick,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _select({
    required String keyName,
    required String label,
    required List<String> ids,
    required String Function(String id) nameOf,
    required String? value,
    required ValueChanged<String?> onChanged,
    String? help,
  }) {
    return _Field(
      label: label,
      help: help,
      child: AppSelect<String>(
        key: ValueKey<String>('filter_$keyName'),
        items: <String>['', ...ids],
        labelOf: (String id) => id.isEmpty ? PatientsStrings.filterAny.tr() : nameOf(id),
        value: value ?? '',
        placeholder: PatientsStrings.filterAny.tr(),
        label: label,
        onChanged: (String id) => setState(() => onChanged(id.isEmpty ? null : id)),
      ),
    );
  }

  Widget _optionSelect(
    String keyName,
    String label,
    List<FilterOption> options,
    String lang,
    String? value,
    ValueChanged<String?> onChanged,
  ) {
    String name(String id) {
      for (final FilterOption o in options) {
        if (o.id == id) {
          return o.nameFor(lang);
        }
      }
      return id;
    }

    return _select(
      keyName: keyName,
      label: label,
      ids: <String>[for (final FilterOption o in options) o.id],
      nameOf: name,
      value: value,
      onChanged: onChanged,
    );
  }

  Widget _patient(BuildContext context, PatientFilterOptions o, String lang) {
    final bool ageOn = _ageFrom.text.trim().isNotEmpty || _ageTo.text.trim().isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _Field(
          label: PatientsStrings.filterStage.tr(),
          help: PatientsStrings.filterStageHelp.tr(),
          child: Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (final PersonStage st in PersonStage.values)
                FilterTouchChip(
                  key: ValueKey<String>('filter_stage_${st.value}'),
                  label: personStageLabel(st).tr(),
                  selected: _f.stages.contains(st),
                  onPressed: () => setState(() {
                    final Set<PersonStage> next = <PersonStage>{..._f.stages};
                    if (!next.remove(st)) {
                      next.add(st);
                    }
                    _f = _f.copyWith(stages: next);
                  }),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSizes.s16),
        AppSegmented<String?>(
          label: PatientsStrings.fieldGender.tr(),
          value: _f.gender,
          onChanged: (String? g) => setState(() => _f = _f.copyWith(gender: () => g)),
          segments: <AppSegment<String?>>[
            AppSegment<String?>(value: null, label: PatientsStrings.filterAny.tr()),
            AppSegment<String?>(value: 'female', label: PatientsStrings.genderFemale.tr()),
            AppSegment<String?>(value: 'male', label: PatientsStrings.genderMale.tr()),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              child: AppTextField(
                key: const ValueKey<String>('filter_age_from'),
                controller: _ageFrom,
                label: PatientsStrings.filterAgeFrom.tr(),
                kind: AppTextFieldKind.number,
                maxLength: 3,
                errorText: _ageError,
                onChanged: (_) => setState(() {}),
              ),
            ),
            const SizedBox(width: AppSizes.s12),
            Expanded(
              child: AppTextField(
                key: const ValueKey<String>('filter_age_to'),
                controller: _ageTo,
                label: PatientsStrings.filterAgeTo.tr(),
                kind: AppTextFieldKind.number,
                maxLength: 3,
                onChanged: (_) => setState(() {}),
              ),
            ),
          ],
        ),
        if (ageOn) ...<Widget>[
          const SizedBox(height: AppSizes.s8),
          AppCheckbox(
            value: _f.includeEstimatedAge,
            label: PatientsStrings.filterAgeEstimated.tr(),
            help: PatientsStrings.filterAgeEstimatedHelp.tr(),
            onChanged: (bool v) => setState(() => _f = _f.copyWith(includeEstimatedAge: v)),
          ),
        ],
        const SizedBox(height: AppSizes.s16),
        if (o.areas.isNotEmpty || _f.area != null) ...<Widget>[
          _select(
            keyName: 'area',
            label: PatientsStrings.fieldArea.tr(),
            ids: <String>[...o.areas, if (_f.area != null && !o.areas.contains(_f.area)) _f.area!],
            nameOf: (String a) => a,
            value: _f.area,
            onChanged: (String? v) => _f = _f.copyWith(area: () => v),
          ),
          const SizedBox(height: AppSizes.s16),
        ],
        if (o.sources.isNotEmpty || _f.source != null) ...<Widget>[
          _select(
            keyName: 'source',
            label: PatientsStrings.heardFrom.tr(),
            ids: <String>[
              ...o.sources,
              if (_f.source != null && !o.sources.contains(_f.source)) _f.source!,
            ],
            nameOf: heardFromLabel,
            value: _f.source,
            onChanged: (String? v) => _f = _f.copyWith(source: () => v),
          ),
          const SizedBox(height: AppSizes.s16),
        ],
        if (o.branches.length > 1) ...<Widget>[
          _optionSelect(
            'branch',
            PatientsStrings.filterFirstBranch.tr(),
            o.branches,
            lang,
            _f.firstBranchId,
            (String? v) => _f = _f.copyWith(firstBranchId: () => v),
          ),
          const SizedBox(height: AppSizes.s16),
        ],
        if (o.tags.isNotEmpty) ...<Widget>[
          AppInfoLabel(label: TagStrings.title.tr(), help: TagStrings.filterHelp.tr()),
          const SizedBox(height: AppSizes.s8),
          _tagPart(context, o, lang, 'all', TagStrings.filterHasAll.tr(), _f.tags.all),
          _tagPart(context, o, lang, 'any', TagStrings.filterHasAny.tr(), _f.tags.any),
          _tagPart(context, o, lang, 'none', TagStrings.filterHasNone.tr(), _f.tags.none),
          const SizedBox(height: AppSizes.s8),
        ],
        AppInfoLabel(
          label: PatientsStrings.alertsTitle.tr(),
          help: PatientsStrings.filterAlertsHelp.tr(),
        ),
        const SizedBox(height: AppSizes.s8),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final AlertKind k in AlertKind.values)
              FilterTouchChip(
                key: ValueKey<String>('filter_alert_${k.value}'),
                label: alertKindLabel(k).tr(),
                selected: _f.alertKinds.contains(k),
                onPressed: () => setState(() {
                  final Set<AlertKind> next = <AlertKind>{..._f.alertKinds};
                  if (!next.remove(k)) {
                    next.add(k);
                  }
                  _f = _f.copyWith(alertKinds: next);
                }),
              ),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        _select(
          keyName: 'payer',
          label: PatientsStrings.payerTitle.tr(),
          ids: <String>[
            PatientFilter.anyPayer,
            PatientFilter.noPayer,
            for (final FilterOption p in o.payers) p.id,
          ],
          nameOf: (String id) => switch (id) {
            PatientFilter.anyPayer => PatientsStrings.filterPayerAny.tr(),
            PatientFilter.noPayer => PatientsStrings.payerNone.tr(),
            _ => <String>[
              for (final FilterOption p in o.payers)
                if (p.id == id) p.nameFor(lang),
              id,
            ].first,
          },
          value: _f.payerId,
          onChanged: (String? v) => _f = _f.copyWith(payerId: () => v),
        ),
        const SizedBox(height: AppSizes.s12),
        AppCheckbox(
          key: const ValueKey<String>('filter_incomplete'),
          value: _f.incompleteOnly,
          label: PatientsStrings.filterIncomplete.tr(),
          help: PatientsStrings.filterIncompleteHelp.tr(),
          onChanged: (bool v) => setState(() => _f = _f.copyWith(incompleteOnly: v)),
        ),
      ],
    );
  }

  Widget _dates(
    String keyName,
    String fromLabel,
    String toLabel,
    TextEditingController from,
    TextEditingController to,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(
          child: AppDateField(
            key: ValueKey<String>('filter_${keyName}_from'),
            controller: from,
            label: fromLabel,
            placeholder: DateInput.format(DateTime(2026, 1, 31)),
          ),
        ),
        const SizedBox(width: AppSizes.s12),
        Expanded(
          child: AppDateField(
            key: ValueKey<String>('filter_${keyName}_to'),
            controller: to,
            label: toLabel,
            placeholder: DateInput.format(DateTime(2026, 1, 31)),
          ),
        ),
      ],
    );
  }

  Widget _visits(BuildContext context, PatientFilterOptions o, String lang) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _select(
          keyName: 'not_seen',
          label: PatientsStrings.filterNotSeen.tr(),
          ids: <String>[for (final int m in _monthChoices) '$m'],
          nameOf: (String m) => PatientsStrings.filterMonths.counted((int.tryParse(m) ?? 0)),
          value: _f.notSeenMonths?.toString(),
          onChanged: (String? v) =>
              _f = _f.copyWith(notSeenMonths: () => v == null ? null : int.parse(v)),
          help: PatientsStrings.filterNotSeenHelp.tr(),
        ),
        const SizedBox(height: AppSizes.s16),
        _dates(
          'last_visit',
          PatientsStrings.filterLastVisitFrom.tr(),
          PatientsStrings.filterLastVisitTo.tr(),
          _lvFrom,
          _lvTo,
        ),
        const SizedBox(height: AppSizes.s16),
        if (o.doctors.isNotEmpty) ...<Widget>[
          _optionSelect(
            'doctor',
            PatientsStrings.filterDoctor.tr(),
            o.doctors,
            lang,
            _f.doctorId,
            (String? v) => _f = _f.copyWith(doctorId: () => v),
          ),
          const SizedBox(height: AppSizes.s16),
        ],
        if (o.departments.isNotEmpty) ...<Widget>[
          _optionSelect(
            'specialty',
            PatientsStrings.filterSpecialty.tr(),
            o.departments,
            lang,
            _f.departmentId,
            (String? v) => _f = _f.copyWith(departmentId: () => v),
          ),
          const SizedBox(height: AppSizes.s16),
        ],
        if (o.diagnoses.isNotEmpty) ...<Widget>[
          _optionSelect(
            'diagnosis',
            PatientsStrings.filterDiagnosis.tr(),
            o.diagnoses,
            lang,
            _f.diagnosisId,
            (String? v) => _f = _f.copyWith(diagnosisId: () => v),
          ),
          const SizedBox(height: AppSizes.s16),
        ],
        AppTextField(
          key: const ValueKey<String>('filter_min_visits'),
          controller: _minVisits,
          label: PatientsStrings.filterMinVisits.tr(),
          kind: AppTextFieldKind.number,
          maxLength: 3,
          errorText: _visitsError,
        ),
        const SizedBox(height: AppSizes.s16),
        _dates(
          'registered',
          PatientsStrings.filterRegisteredFrom.tr(),
          PatientsStrings.filterRegisteredTo.tr(),
          _regFrom,
          _regTo,
        ),
      ],
    );
  }

  Widget _bookings(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSegmented<BookingFilter?>(
          value: _f.booking,
          onChanged: (BookingFilter? b) => setState(() => _f = _f.copyWith(booking: () => b)),
          segments: <AppSegment<BookingFilter?>>[
            AppSegment<BookingFilter?>(value: null, label: PatientsStrings.filterAny.tr()),
            AppSegment<BookingFilter?>(
              value: BookingFilter.hasUpcoming,
              label: PatientsStrings.filterBookingHas.tr(),
            ),
            AppSegment<BookingFilter?>(
              value: BookingFilter.noUpcoming,
              label: PatientsStrings.filterBookingNone.tr(),
            ),
          ],
        ),
        const SizedBox(height: AppSizes.s16),
        AppTextField(
          key: const ValueKey<String>('filter_min_no_shows'),
          controller: _minNoShows,
          label: PatientsStrings.filterMinNoShows.tr(),
          kind: AppTextFieldKind.number,
          maxLength: 3,
          errorText: _noShowsError,
        ),
      ],
    );
  }

  Widget _money(BuildContext context, PatientFilterOptions o) {
    final CurrencyCode currency = CurrencyCode.of(o.currency);
    final int? more = _f.owesMoreThanMinor;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppSegmented<MoneyFilter?>(
          value: _f.money,
          onChanged: (MoneyFilter? m) => setState(() => _f = _f.copyWith(money: () => m)),
          segments: <AppSegment<MoneyFilter?>>[
            AppSegment<MoneyFilter?>(value: null, label: PatientsStrings.filterAny.tr()),
            AppSegment<MoneyFilter?>(
              value: MoneyFilter.owes,
              label: PatientsStrings.filterOwes.tr(),
            ),
            AppSegment<MoneyFilter?>(
              value: MoneyFilter.credit,
              label: PatientsStrings.filterCredit.tr(),
            ),
          ],
        ),
        if (_f.money == MoneyFilter.owes) ...<Widget>[
          const SizedBox(height: AppSizes.s16),
          AppMoneyField(
            key: ValueKey<String>('filter_owes_more_${o.currency}'),
            currency: currency,
            initial: more == null ? null : Money(more, currency),
            label: PatientsStrings.filterOwesMoreThan.tr(),
            onChanged: (Money? m) => _f = _f.copyWith(
              owesMoreThanMinor: () => m == null || m.minor <= 0 ? null : m.minor,
            ),
          ),
        ],
      ],
    );
  }
}

/// A group title inside the sheet.
class _Section extends StatelessWidget {
  const _Section({required this.title, this.help, this.first = false});

  final String title;
  final String? help;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return Padding(
      padding: EdgeInsetsDirectional.only(top: first ? 0 : AppSizes.s24, bottom: AppSizes.s12),
      child: AppInfoLabel(
        label: title,
        help: help,
        style: context.type.bodyStrong.copyWith(color: c.textPrimary),
      ),
    );
  }
}

/// A labelled control.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child, this.help});

  final String label;
  final String? help;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4 + 2),
          child: AppInfoLabel(label: label, help: help),
        ),
        child,
      ],
    );
  }
}
