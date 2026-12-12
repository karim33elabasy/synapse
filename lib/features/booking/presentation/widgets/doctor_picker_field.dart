import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/time_input.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/booking/domain/rules/doctor_choice.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

/// "Who will see the patient": specialty chips first, then that specialty's doctors as rows with the
/// first available one already chosen by the app. One tap switches to a doctor the patient asked for.
/// Shared by the Book sheet and the walk-in sheet; [keyPrefix] names the keys (`book`, `walk_in`).
class DoctorPickerField extends StatefulWidget {
  const DoctorPickerField({
    required this.keyPrefix,
    required this.picker,
    required this.selected,
    required this.byApp,
    required this.onSpecialty,
    required this.onTodayOnly,
    required this.onSearch,
    required this.onDoctor,
    super.key,
  });

  final String keyPrefix;
  final DoctorPicker picker;
  final DoctorEntity? selected;

  /// The app chose [selected] itself (the first available doctor).
  final bool byApp;
  final ValueChanged<String?> onSpecialty;
  final ValueChanged<bool> onTodayOnly;
  final ValueChanged<String> onSearch;
  final ValueChanged<DoctorEntity> onDoctor;

  /// Rows shown before "Show all doctors".
  static const int shortList = 4;

  @override
  State<DoctorPickerField> createState() => _DoctorPickerFieldState();
}

class _DoctorPickerFieldState extends State<DoctorPickerField> {
  final TextEditingController _search = TextEditingController();
  bool _all = false;

  @override
  void didUpdateWidget(DoctorPickerField old) {
    super.didUpdateWidget(old);
    // The cubit clears the search when a doctor or a specialty is chosen.
    if (widget.picker.query.isEmpty && _search.text.isNotEmpty) {
      _search.clear();
    }
    if (old.picker.departmentId != widget.picker.departmentId ||
        old.picker.todayOnly != widget.picker.todayOnly) {
      _all = false;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _clock(int minutes) =>
      TimeInput.clock(minutes, amLabel: TimeStrings.am.tr(), pmLabel: TimeStrings.pm.tr());

  /// "Works today · 3 waiting now" then "First free time: today 4:30 PM".
  String _about(DoctorOption o, String lang, {required bool withSpecialty}) {
    final DoctorPicker p = widget.picker;
    final List<String> first = <String>[
      if (withSpecialty && (o.doctor.departmentName ?? '').isNotEmpty) o.doctor.departmentName!,
    ];
    if (!o.known) {
      return first.join(' · ');
    }
    if (o.worksToday) {
      first.add(BookingStrings.worksToday.tr());
      if (o.waiting != null) {
        first.add(BookingStrings.waitingNow.tr(args: <String>['${o.waiting}']));
      }
    } else if (o.nextWorkDay != null) {
      first.add(
        BookingStrings.nextWorkDay.tr(args: <String>[AppFormat.weekdayDate(o.nextWorkDay!, lang)]),
      );
    } else {
      first.add(BookingStrings.noWorkDays.tr());
    }
    final DateTime? free = o.freeDay;
    final String time = o.freeMin == null ? '' : _clock(o.freeMin!);
    final String? second = o.nextWorkDay == null
        ? null
        : free == null
        ? BookingStrings.noFreeSoon.tr()
        : free == p.today
        ? BookingStrings.freeToday.tr(args: <String>[time])
        // A walk-in is for today only: a later day says nothing useful here.
        : p.walkIn
        ? null
        : BookingStrings.freeOn.tr(
            args: <String>[
              '${AppFormat.weekday(free, lang, short: true)} ${AppFormat.dayMonth(free, lang)}',
              time,
            ],
          );
    return <String>[first.join(' · '), ?second].join('\n');
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final DoctorPicker p = widget.picker;
    final String k = widget.keyPrefix;
    final List<DepartmentEntity> specialties = p.showsSpecialties
        ? p.specialties
        : const <DepartmentEntity>[];
    final List<DoctorOption> rows = p.rows;
    final String? selectedId = widget.selected?.id;
    final String? bestId = p.firstAvailable?.doctor.id;
    final bool searching = p.query.trim().isNotEmpty;
    // Short by default; the chosen doctor always stays in view.
    final bool cut = !_all && !searching && rows.length > DoctorPickerField.shortList;
    final List<DoctorOption> shown = cut
        ? <DoctorOption>[
            ...rows.take(DoctorPickerField.shortList),
            for (final DoctorOption o in rows.skip(DoctorPickerField.shortList))
              if (o.doctor.id == selectedId) o,
          ]
        : rows;
    final bool mixed = p.specialties.length > 1 && (p.specialtyId == null || searching);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(
          (specialties.isEmpty ? BookingStrings.fieldDoctor : BookingStrings.fieldSpecialty).tr(),
          style: context.type.label,
        ),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final DepartmentEntity d in specialties)
              AppChip(
                key: ValueKey<String>('${k}_specialty_${d.id}'),
                label: d.displayName(lang),
                dot: AppColors.departmentHues[d.colorIndex % AppColors.departmentHues.length],
                selected: p.departmentId == d.id && !p.todayOnly,
                onPressed: () => widget.onSpecialty(p.departmentId == d.id ? null : d.id),
              ),
            if (p.doctors.length > 1)
              AppChip(
                key: ValueKey<String>('${k}_today_doctors'),
                label: BookingStrings.todayDoctors.tr(),
                icon: AppIcons.calendar,
                selected: p.todayOnly,
                onPressed: () => widget.onTodayOnly(!p.todayOnly),
              ),
          ],
        ),
        if (p.doctors.length > DoctorPickerField.shortList)
          AppTextField(
            key: ValueKey<String>('${k}_doctor_search'),
            controller: _search,
            placeholder: BookingStrings.searchDoctor.tr(),
            help: BookingStrings.doctorSearchHelp.tr(),
            prefixIcon: AppIcons.search,
            onChanged: widget.onSearch,
          ),
        if (p.waitsForSpecialty)
          Text(
            BookingStrings.chooseSpecialty.tr(),
            key: ValueKey<String>('${k}_choose_specialty'),
            style: context.type.caption,
          )
        else if (rows.isEmpty && p.doctors.isNotEmpty)
          AppStatusChip(
            key: ValueKey<String>('${k}_no_doctor'),
            label:
                (searching
                        ? BookingStrings.noDoctorNamed
                        : p.todayOnly
                        ? BookingStrings.noDoctorToday
                        : BookingStrings.noDoctorInSpecialty)
                    .tr(),
            tone: AppTone.warning,
          ),
        for (final DoctorOption o in shown)
          AppListTile(
            key: ValueKey<String>('${k}_doctor_${o.doctor.id}'),
            title: o.doctor.displayName,
            subtitle: Text(_about(o, lang, withSpecialty: mixed), style: context.type.caption),
            selected: o.doctor.id == selectedId,
            leading: Icon(
              o.doctor.id == selectedId ? AppIcons.checkCircle : AppIcons.doctors,
              size: AppSizes.s20,
              color: o.doctor.id == selectedId ? context.colors.primary : context.colors.textMuted,
            ),
            trailing: o.doctor.id == bestId
                ? AppStatusChip(label: BookingStrings.firstFree.tr(), tone: AppTone.success)
                : (p.walkIn && o.known && !o.worksToday)
                ? AppStatusChip(label: BookingStrings.notToday.tr(), tone: AppTone.warning)
                : null,
            onPressed: () => widget.onDoctor(o.doctor),
          ),
        if (cut)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: ValueKey<String>('${k}_doctor_all'),
              label: BookingStrings.showAllDoctors.tr(args: <String>['${rows.length}']),
              variant: AppButtonVariant.ghost,
              onPressed: () => setState(() => _all = true),
            ),
          ),
        if (widget.byApp && selectedId != null && rows.length > 1)
          Text(
            BookingStrings.pickedByApp.tr(),
            key: ValueKey<String>('${k}_picked_by_app'),
            style: context.type.caption,
          ),
      ],
    );
  }
}
