import 'dart:async';
import 'dart:ui' as ui;

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/failure/failure_text.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/core/widgets/app_week_grid.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/params/booking_params.dart';
import 'package:synapse/features/booking/domain/rules/free_times.dart';
import 'package:synapse/features/booking/presentation/book_sheet.dart';
import 'package:synapse/features/booking/presentation/booking_factory.dart';
import 'package:synapse/features/booking/presentation/manager/calendar_cubit.dart';
import 'package:synapse/features/booking/presentation/widgets/away_label.dart';
import 'package:synapse/features/booking/presentation/widgets/day_grid.dart';
import 'package:synapse/features/booking/presentation/widgets/patient_appointments_section.dart';
import 'package:synapse/features/booking/presentation/widgets/reason_picker.dart';
import 'package:synapse/features/booking/presentation/widgets/request_answer_buttons.dart';
import 'package:synapse/features/booking/presentation/widgets/website_mark.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/covered_for_label.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_day_status_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';

enum CalendarTab { day, week, confirm }

String _time(AppointmentEntity a) =>
    a.startsMin == null ? BookingStrings.walkInNoTime.tr() : clockText(a.startsMin!);

/// The calendar (specs/004 ui-contract "Calendar").
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({this.canManage = true, this.openConflictOf, super.key});

  /// The member may book, change and cancel (`appointments.manage`).
  final bool canManage;

  /// Opens the conflict sheet of a clashing booking; true when it opened one.
  final Future<bool> Function(BuildContext context, String appointmentId)? openConflictOf;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  CalendarTab _tab = CalendarTab.day;

  /// Scrolls whichever view is open (the day grid, the week or the confirm list). The header
  /// follows it: it folds to one row when the user scrolls down and opens again at the top.
  final ScrollController _scroll = ScrollController();

  /// The page's own focus, so its keys work as soon as it opens (the shell holds the focus first).
  final FocusNode _focus = FocusNode(debugLabel: 'calendar');
  bool _collapsed = false;

  /// A window too short for the full header: it starts folded and only the user opens it.
  bool? _short;

  /// Where the last scroll down started from (0 at the top, or where the user opened the header).
  double _anchor = 0;

  static const double _shortHeight = 700;
  static const double _collapseAfter = 24;
  static const double _pageStep = 0.8;
  static const double _narrowBar = 600;
  static const double _weekMinWidth = 980;

  CalendarCubit get _cubit => context.read<CalendarCubit>();

  double get _offset => _scroll.hasClients ? _scroll.positions.last.pixels : 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _focus.requestFocus();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool short = MediaQuery.sizeOf(context).height < _shortHeight;
    if (short != _short) {
      _short = short;
      if (short) {
        _collapsed = true;
      } else if (_offset <= 0) {
        _collapsed = false;
      }
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients) {
      return;
    }
    final ScrollPosition p = _scroll.positions.last;
    final double px = p.pixels;
    if (px < _anchor) {
      _anchor = px < 0 ? 0 : px;
    }
    if (!_collapsed && px > _anchor + _collapseAfter) {
      _setCollapsed(true);
    } else if (_collapsed && px <= 0 && p.maxScrollExtent > 0 && _short != true) {
      // Back at the top. Not when nothing is left to scroll: folding made everything fit, and
      // opening again would only start the same fold on the next touch.
      _setCollapsed(false);
    }
  }

  void _setCollapsed(bool value) {
    if (_collapsed == value) {
      return;
    }
    _collapsed = value;
    // A focused control of the form that leaves must not take the page's keys with it.
    if (_focus.hasFocus) {
      _focus.requestFocus();
    }
    // A scroll position can change while the frame is being laid out; rebuild after it.
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {});
        }
      });
    } else {
      setState(() {});
    }
  }

  /// The user opens or folds the header. Opened in the middle of the day it stays open until the
  /// next scroll down.
  void _toggle(bool collapsed) {
    _anchor = _offset < 0 ? 0 : _offset;
    _setCollapsed(collapsed);
  }

  /// Scrolls the open view by a share of what is visible (Page Up, Page Down, Home, End).
  void _scrollBy(double pages) {
    if (!_scroll.hasClients) {
      return;
    }
    final ScrollPosition p = _scroll.positions.last;
    final double target = (p.pixels + pages * p.viewportDimension).clamp(
      p.minScrollExtent,
      p.maxScrollExtent,
    );
    unawaited(
      p.animateTo(
        target,
        duration: AppMotion.of(context, AppMotion.quick),
        curve: AppMotion.easeOut,
      ),
    );
  }

  void _showTab(CalendarTab t) {
    setState(() {
      _tab = t;
      // The new view starts at its top.
      _anchor = 0;
      _collapsed = _short ?? false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool rtl = Directionality.of(context) == ui.TextDirection.rtl;
    return BlocConsumer<CalendarCubit, CalendarState>(
      listenWhen: (CalendarState a, CalendarState b) =>
          (b.failure != null && a.failure != b.failure) || a.done != b.done,
      listener: (BuildContext context, CalendarState s) => s.failure != null
          ? AppToast.show(
              context,
              message: s.failure!.text(context.locale.languageCode),
              tone: AppTone.danger,
            )
          : AppToast.show(context, message: BookingStrings.changed.tr(), tone: AppTone.success),
      builder: (BuildContext context, CalendarState s) {
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            // Arrows follow the reading direction: in Arabic, left is the next day.
            const SingleActivator(LogicalKeyboardKey.arrowLeft): () => _cubit.moveDay(rtl ? 1 : -1),
            const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
                _cubit.moveDay(rtl ? -1 : 1),
            const SingleActivator(LogicalKeyboardKey.keyT): _cubit.goToday,
            // The open view scrolls from the keyboard wherever the focus is on the page.
            const SingleActivator(LogicalKeyboardKey.pageDown): () => _scrollBy(_pageStep),
            const SingleActivator(LogicalKeyboardKey.pageUp): () => _scrollBy(-_pageStep),
            const SingleActivator(LogicalKeyboardKey.home): () =>
                _scrollBy(double.negativeInfinity),
            const SingleActivator(LogicalKeyboardKey.end): () => _scrollBy(double.infinity),
          },
          child: Focus(
            focusNode: _focus,
            autofocus: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _header(context, s),
                Expanded(
                  child: !s.loaded
                      ? const AppSkeleton(rows: 4)
                      : switch (_tab) {
                          CalendarTab.day => _dayView(context, s),
                          CalendarTab.week => _weekView(context, s),
                          CalendarTab.confirm => _confirmView(context, s),
                        },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // Header -----------------------------------------------------------------------------------

  /// Everything above the view. Full: title, tabs, day, doctor, legend and the late strip. Folded:
  /// one row with the day, what is shown and "Book". The height change is animated; the two forms
  /// cross-fade.
  Widget _header(BuildContext context, CalendarState s) {
    return AnimatedSize(
      key: const ValueKey<String>('calendar_header'),
      duration: AppMotion.of(context, AppMotion.gentle),
      curve: AppMotion.emphasized,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: AppMotion.of(context, AppMotion.quick),
        switchInCurve: AppMotion.easeOut,
        switchOutCurve: AppMotion.easeOut,
        // The form that leaves does not hold the height: it fades out over the new one.
        layoutBuilder: (Widget? current, List<Widget> previous) => Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            for (final Widget w in previous)
              PositionedDirectional(top: 0, start: 0, end: 0, child: IgnorePointer(child: w)),
            ?current,
          ],
        ),
        child: _collapsed
            ? KeyedSubtree(
                key: const ValueKey<String>('calendar_header_compact'),
                child: _compactBar(context, s),
              )
            : KeyedSubtree(
                key: const ValueKey<String>('calendar_header_full'),
                child: _fullHeader(context, s),
              ),
      ),
    );
  }

  Widget? _bookButton(BuildContext context, {bool hint = true}) => widget.canManage
      ? AppButton(
          key: const ValueKey<String>('calendar_book'),
          label: BookingStrings.book.tr(),
          icon: AppIcons.add,
          shortcutHint: hint ? 'Ctrl+B' : null,
          onPressed: () => unawaited(openBookSheet(context)),
        )
      : null;

  DoctorEntity? _weekDoctor(CalendarState s) =>
      s.doctors.where((DoctorEntity d) => d.id == s.weekDoctorId).firstOrNull;

  Widget _fullHeader(BuildContext context, CalendarState s) {
    final List<AppointmentEntity> late = s.lateToClose;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppPageHeader(
          title: BookingStrings.calendarTitle.tr(),
          help: BookingStrings.calendarHelp.tr(),
          primaryAction: _bookButton(context),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Expanded(
              // Tabs and the day share a row when the width allows, and wrap when it does not.
              child: Wrap(
                spacing: AppSizes.s24,
                runSpacing: AppSizes.s8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  AppTabs<CalendarTab>(
                    value: _tab,
                    onChanged: _showTab,
                    tabs: <AppTab<CalendarTab>>[
                      AppTab<CalendarTab>(
                        value: CalendarTab.day,
                        label: BookingStrings.tabDay.tr(),
                      ),
                      AppTab<CalendarTab>(
                        value: CalendarTab.week,
                        label: BookingStrings.tabWeek.tr(),
                      ),
                      AppTab<CalendarTab>(
                        value: CalendarTab.confirm,
                        label: BookingStrings.tabConfirm.tr(),
                      ),
                    ],
                  ),
                  if (_tab != CalendarTab.confirm)
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSizes.s8,
                      children: <Widget>[
                        ..._dayButtons(context),
                        if (s.day != null)
                          Flexible(
                            child: Text(
                              AppFormat.weekdayDate(s.day!, context.locale.languageCode),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.type.title,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
            AppIconButton(
              key: const ValueKey<String>('calendar_collapse'),
              icon: AppIcons.chevronUp,
              tooltip: BookingStrings.calendarShowLess.tr(),
              onPressed: () => _toggle(true),
            ),
          ],
        ),
        const SizedBox(height: AppSizes.s12),
        if (_tab == CalendarTab.week)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: AppSelect<DoctorEntity>(
                  key: const ValueKey<String>('week_doctor'),
                  label: BookingStrings.weekDoctor.tr(),
                  items: s.doctors,
                  labelOf: (DoctorEntity d) => d.displayName,
                  value: _weekDoctor(s),
                  placeholder: BookingStrings.weekDoctor.tr(),
                  onChanged: (DoctorEntity d) => _cubit.chooseWeekDoctor(d.id),
                ),
              ),
            ),
          ),
        if (_tab == CalendarTab.day)
          // The legend is one line that scrolls sideways; it never stacks rows above the grid.
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: SingleChildScrollView(
              key: const ValueKey<String>('calendar_legend'),
              scrollDirection: Axis.horizontal,
              child: Row(
                spacing: AppSizes.s8,
                children: <Widget>[
                  for (final AppointmentStatus st in AppointmentStatus.values)
                    AppStatusChip(
                      label: appointmentStatusLabel(st),
                      tone: appointmentStatusTone(st),
                    ),
                ],
              ),
            ),
          ),
        if (_tab == CalendarTab.day && widget.canManage && late.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
            child: AppCard(
              child: Row(
                children: <Widget>[
                  Expanded(child: Text(BookingStrings.late.tr(), style: context.type.bodyStrong)),
                  AppButton(
                    key: const ValueKey<String>('mark_no_shows'),
                    label: BookingStrings.markNoShows.tr(args: <String>['${late.length}']),
                    variant: AppButtonVariant.secondary,
                    onPressed: () => unawaited(_cubit.noShow(late)),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  /// One row: the day with previous, today and next; what is shown as a chip; "Book". A tap on
  /// the day, the chip or the arrow opens the full header.
  Widget _compactBar(BuildContext context, CalendarState s) {
    final String lang = context.locale.languageCode;
    final int late = _tab == CalendarTab.day && widget.canManage ? s.lateToClose.length : 0;
    final String title = _tab == CalendarTab.confirm
        ? BookingStrings.tabConfirm.tr()
        : (s.day == null
              ? ''
              : '${AppFormat.weekday(s.day!, lang, short: true)} ${AppFormat.dayMonth(s.day!, lang)}');
    final String chip = switch (_tab) {
      CalendarTab.day => BookingStrings.tabDay.tr(),
      CalendarTab.week => _weekDoctor(s)?.displayName ?? BookingStrings.tabWeek.tr(),
      CalendarTab.confirm => '',
    };
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints box) {
          final bool narrow = box.maxWidth < _narrowBar;
          final Widget? book = _bookButton(context, hint: !narrow);
          return Row(
            spacing: AppSizes.s8,
            children: <Widget>[
              if (_tab != CalendarTab.confirm) ..._dayButtons(context, hint: !narrow),
              Expanded(
                child: AppPressable(
                  key: const ValueKey<String>('calendar_compact_date'),
                  semanticLabel: title,
                  onPressed: () => _toggle(false),
                  builder: (BuildContext context, PressState _) => Padding(
                    padding: const EdgeInsetsDirectional.symmetric(vertical: AppSizes.s8),
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.title,
                    ),
                  ),
                ),
              ),
              if (late > 0)
                AppStatusChip(
                  label: '$late · ${BookingStrings.late.tr()}',
                  tone: AppTone.warning,
                  icon: AppIcons.warning,
                ),
              if (chip.isNotEmpty && !narrow)
                Flexible(
                  child: AppChip(
                    key: const ValueKey<String>('calendar_compact_chip'),
                    label: chip,
                    icon: _tab == CalendarTab.week ? AppIcons.doctors : AppIcons.calendar,
                    selected: true,
                    onPressed: () => _toggle(false),
                  ),
                ),
              ?book,
              AppIconButton(
                key: const ValueKey<String>('calendar_expand'),
                icon: AppIcons.chevronDown,
                tooltip: BookingStrings.calendarShowAll.tr(),
                onPressed: () => _toggle(false),
              ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _dayButtons(BuildContext context, {bool hint = true}) => <Widget>[
    AppIconButton(
      key: const ValueKey<String>('calendar_prev'),
      icon: AppIcons.back(context),
      tooltip: BookingStrings.previous.tr(),
      onPressed: () => _cubit.moveDay(-1),
    ),
    AppButton(
      key: const ValueKey<String>('calendar_today'),
      label: BookingStrings.goToday.tr(),
      variant: AppButtonVariant.secondary,
      shortcutHint: hint ? 'T' : null,
      onPressed: _cubit.goToday,
    ),
    AppIconButton(
      key: const ValueKey<String>('calendar_next'),
      icon: AppIcons.next(context),
      tooltip: BookingStrings.next.tr(),
      onPressed: () => _cubit.moveDay(1),
    ),
  ];

  // Day --------------------------------------------------------------------------------------

  Widget _dayView(BuildContext context, CalendarState s) {
    final List<AppointmentEntity> all = s.calendar.appointments;
    // Every working doctor of the branch, plus any other doctor who still has bookings here
    // (turned off, or no longer at this branch), so no booking is hidden.
    final Set<String> listed = <String>{for (final DoctorEntity d in s.doctors) d.id};
    final Map<String, String> others = <String, String>{
      for (final AppointmentEntity a in all)
        if (!listed.contains(a.doctorId)) a.doctorId: a.doctorName ?? '',
    };
    final List<DoctorEntity> doctors = <DoctorEntity>[
      ...s.doctors,
      for (final MapEntry<String, String> e in others.entries)
        DoctorEntity(
          id: e.key,
          name: e.value,
          departmentId: '',
          offersAllOfSpecialty: false,
          isActive: false,
        ),
    ];
    if (all.isEmpty && doctors.isEmpty) {
      return AppEmptyState(icon: AppIcons.calendar, title: BookingStrings.noBookingsDay.tr());
    }
    return DayGrid(
      day: s.day ?? s.today ?? DateTime.now(),
      doctors: doctors,
      appointments: all,
      hours: s.hours,
      clashIds: s.calendar.clashIds,
      isLate: s.isLate,
      verticalController: _scroll,
      onOpen: (AppointmentEntity a) async {
        if (s.calendar.clashIds.contains(a.id) && widget.openConflictOf != null) {
          if (await widget.openConflictOf!(context, a.id)) {
            return;
          }
        }
        if (context.mounted) {
          await _details(context, a);
        }
      },
      canMove: widget.canManage,
      onDrop: (AppointmentEntity a, String doctorId, int startsMin) async {
        await _cubit.reschedule(
          a,
          s.day ?? DateTime.parse(a.date),
          startsMin,
          doctorId: doctorId == a.doctorId ? null : doctorId,
        );
      },
    );
  }

  Future<void> _details(BuildContext context, AppointmentEntity a) async {
    final CalendarCubit cubit = _cubit;
    final bool waiting =
        a.status == AppointmentStatus.booked || a.status == AppointmentStatus.confirmed;
    await showAppSideSheet<void>(
      context,
      builder: (BuildContext sheet) => AppSideSheet(
        title: BookingStrings.detailsTitle.tr(),
        closeTooltip: CommonStrings.back.tr(),
        onCloseRequested: () => Navigator.of(sheet).pop(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppInfoRow(label: BookingStrings.fieldPatient.tr(), value: a.patientName ?? ''),
            AppInfoRow(
              label: BookingStrings.fieldDoctor.tr(),
              value: appointmentDoctorText(a) ?? '',
            ),
            if (a.serviceName != null)
              AppInfoRow(label: BookingStrings.fieldService.tr(), value: a.serviceName!),
            AppInfoRow(label: BookingStrings.fieldTime.tr(), value: '${a.date} · ${_time(a)}'),
            if (websiteMark(a, evenIfRequest: true) case final String mark)
              AppInfoRow(label: BookingStrings.sourceFrom.tr(), value: mark),
            if ((a.notes ?? '').isNotEmpty)
              AppInfoRow(label: BookingStrings.fieldNotes.tr(), value: a.notes!),
            AppStatusChip(
              label: appointmentStatusLabel(a.status),
              tone: appointmentStatusTone(a.status),
            ),
            // A website request (specs/024 FR-034a): confirm makes it a booking, decline frees the place. It cannot
            // arrive, move or be cancelled until it is confirmed.
            if (widget.canManage && a.status.isRequest && cubit.answerRequestUsecase != null)
              RequestAnswerButtons(
                appointment: a,
                onAnswer: ({required bool confirm, String? reason}) async {
                  if (await cubit.answerRequest(a, confirm: confirm, reason: reason) &&
                      sheet.mounted) {
                    Navigator.of(sheet).pop();
                  }
                },
              ),
            // A request moves like a booking and stays a request; it has no other action until it is answered.
            if (widget.canManage && a.status.isRequest && a.startsMin != null)
              AppButton(
                key: const ValueKey<String>('details_move_request'),
                label: BookingStrings.actionChangeTime.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () async {
                  Navigator.of(sheet).pop();
                  await _reschedule(context, cubit, a);
                },
              ),
            if (widget.canManage && waiting)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  if (a.date == _dayKey(cubit.state.today))
                    AppButton(
                      key: const ValueKey<String>('details_arrived'),
                      label: BookingStrings.actionArrived.tr(),
                      onPressed: () async {
                        Navigator.of(sheet).pop();
                        await cubit.arrive(a);
                      },
                    ),
                  if (a.startsMin != null)
                    AppButton(
                      key: const ValueKey<String>('details_change_time'),
                      label: BookingStrings.actionChangeTime.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () async {
                        Navigator.of(sheet).pop();
                        await _reschedule(context, cubit, a);
                      },
                    ),
                  AppButton(
                    key: const ValueKey<String>('details_cancel'),
                    label: BookingStrings.actionCancel.tr(),
                    variant: AppButtonVariant.danger,
                    onPressed: () async {
                      final PickedReason? r = await pickReason(
                        sheet,
                        title: BookingStrings.cancelTitle.tr(),
                        reasons: cubit.state.rules.cancelReasons,
                        list: 'cancel',
                      );
                      if (r != null && await cubit.cancel(a, r) && sheet.mounted) {
                        Navigator.of(sheet).pop();
                      }
                    },
                  ),
                  if (cubit.state.isLate(a))
                    AppButton(
                      key: const ValueKey<String>('details_no_show'),
                      label: BookingStrings.actionNoShow.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () async {
                        Navigator.of(sheet).pop();
                        await cubit.noShow(<AppointmentEntity>[a]);
                      },
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  static String _dayKey(DateTime? d) => d == null
      ? ''
      : '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  Future<void> _reschedule(BuildContext context, CalendarCubit cubit, AppointmentEntity a) {
    return showAppSideSheet<void>(
      context,
      builder: (BuildContext sheet) =>
          _RescheduleSheet(cubit: cubit, appointment: a, onClose: () => Navigator.of(sheet).pop()),
    );
  }

  // Week -------------------------------------------------------------------------------------

  Widget _weekView(BuildContext context, CalendarState s) {
    final DoctorEntity? doctor = _weekDoctor(s);
    final DateTime base = s.day ?? s.today ?? DateTime.now();
    final DateTime start = s.weekStartOf(base);
    if (doctor == null) {
      return const SizedBox.shrink();
    }
    final Widget grid = AppWeekGrid<DoctorEntity>(
      rows: <DoctorEntity>[doctor],
      rowLabel: (DoctorEntity d) => d.displayName,
      weekStart: s.rules.weekStart,
      today: s.today ?? base,
      blocksFor: (DoctorEntity d, int weekday) {
        final DateTime day = DateTime(
          start.year,
          start.month,
          start.day + (weekday - s.rules.weekStart + 7) % 7,
        );
        final String key = _dayKey(day);
        final DoctorDayStatus? away = s.hours[d.id]?.statusOn(day);
        return <Widget>[
          if (away != null && away.isAbsent)
            AppStatusChip(
              key: ValueKey<String>('week_away_$key'),
              label: awayText(away, withHours: true),
              tone: AppTone.danger,
            ),
          for (final AppointmentEntity a in s.week.where(
            (AppointmentEntity x) => x.date == key && x.status.isLive,
          ))
            AppStatusChip(
              label: '${_time(a)} ${a.patientName ?? ''}',
              tone: appointmentStatusTone(a.status),
            ),
        ];
      },
    );
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) => ListView(
        key: const ValueKey<String>('week_list'),
        controller: _scroll,
        children: <Widget>[
          // Seven readable days: on a narrow window the week scrolls sideways instead of
          // squeezing each day.
          if (box.maxWidth >= _weekMinWidth)
            grid
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: _weekMinWidth, child: grid),
            ),
        ],
      ),
    );
  }

  // Confirm tomorrow -------------------------------------------------------------------------

  Widget _confirmView(BuildContext context, CalendarState s) {
    final String lang = context.locale.languageCode;
    final DateTime? day = s.confirm.day;
    if (day == null) {
      return AppEmptyState(icon: AppIcons.phone, title: BookingStrings.confirmNone.tr());
    }
    String stateLabel(ConfirmState c) => switch (c) {
      ConfirmState.none => BookingStrings.confirmStateNone,
      ConfirmState.confirmed => BookingStrings.confirmStateConfirmed,
      ConfirmState.noAnswer => BookingStrings.confirmStateNoAnswer,
    }.tr();
    return ListView(
      controller: _scroll,
      children: <Widget>[
        Text(
          BookingStrings.confirmHeading.tr(args: <String>[AppFormat.weekdayDate(day, lang)]),
          style: context.type.title,
        ),
        const SizedBox(height: AppSizes.s12),
        for (final AppointmentEntity a in s.confirm.appointments)
          AppListTile(
            key: ValueKey<String>('confirm_${a.id}'),
            title: '${_time(a)} · ${a.patientName ?? ''}',
            subtitle: Text(
              <String>[
                ?appointmentDoctorText(a),
                ?a.patientPhone,
                stateLabel(a.confirmState),
              ].join(' · '),
              style: context.type.caption,
            ),
            trailing: widget.canManage
                ? Wrap(
                    spacing: AppSizes.s4,
                    children: <Widget>[
                      AppButton(
                        key: ValueKey<String>('confirm_yes_${a.id}'),
                        label: BookingStrings.confirmYes.tr(),
                        variant: AppButtonVariant.soft,
                        onPressed: () => unawaited(_cubit.confirmCall(a, ConfirmOutcome.confirmed)),
                      ),
                      AppButton(
                        key: ValueKey<String>('confirm_no_answer_${a.id}'),
                        label: BookingStrings.confirmNoAnswer.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: () => unawaited(_cubit.confirmCall(a, ConfirmOutcome.noAnswer)),
                      ),
                      AppButton(
                        key: ValueKey<String>('confirm_cancel_${a.id}'),
                        label: BookingStrings.actionCancel.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: () async {
                          final PickedReason? r = await pickReason(
                            context,
                            title: BookingStrings.cancelTitle.tr(),
                            reasons: _cubit.state.rules.cancelReasons,
                            list: 'cancel',
                          );
                          if (r != null) {
                            await _cubit.confirmCall(a, ConfirmOutcome.cancelled, r);
                          }
                        },
                      ),
                    ],
                  )
                : null,
          ),
      ],
    );
  }
}

/// "Change time": another day and one of the doctor's free times.
class _RescheduleSheet extends StatefulWidget {
  const _RescheduleSheet({required this.cubit, required this.appointment, required this.onClose});

  final CalendarCubit cubit;
  final AppointmentEntity appointment;
  final VoidCallback onClose;

  @override
  State<_RescheduleSheet> createState() => _RescheduleSheetState();
}

class _RescheduleSheetState extends State<_RescheduleSheet> {
  late DateTime _day;
  FreeTime? _time;
  StreamSubscription<Either<Failure, List<FreeTime>>>? _sub;
  List<FreeTime> _free = const <FreeTime>[];

  @override
  void initState() {
    super.initState();
    _day = DateTime.parse(widget.appointment.date);
    _watch();
  }

  void _watch() {
    unawaited(_sub?.cancel());
    _sub = widget.cubit.freeTimes(widget.appointment, _day).listen((
      Either<Failure, List<FreeTime>> r,
    ) {
      if (mounted) {
        setState(() => _free = r.getOrElse(() => const <FreeTime>[]));
      }
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTime today = widget.cubit.state.today ?? _day;
    return AppSideSheet(
      title: BookingStrings.rescheduleTitle.tr(),
      closeTooltip: CommonStrings.back.tr(),
      onCloseRequested: widget.onClose,
      footer: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: AppButton(
          key: const ValueKey<String>('reschedule_save'),
          label: BookingStrings.rescheduleSave.tr(),
          disabledReason: BookingStrings.pickTimeToSave.tr(),
          onPressed: _time == null
              ? null
              : () async {
                  if (await widget.cubit.reschedule(widget.appointment, _day, _time!.startsMin)) {
                    widget.onClose();
                  }
                },
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(widget.appointment.patientName ?? '', style: context.type.subtitle),
          Wrap(
            spacing: AppSizes.s8,
            runSpacing: AppSizes.s8,
            children: <Widget>[
              for (int i = 0; i < 14; i++)
                Builder(
                  builder: (BuildContext _) {
                    final DateTime d = DateTime(today.year, today.month, today.day + i);
                    return AppChip(
                      label: i == 0
                          ? BookingStrings.today.tr()
                          : '${TimeStrings.weekday(d.weekday).tr()} ${d.day}',
                      selected: d == _day,
                      onPressed: () {
                        setState(() {
                          _day = d;
                          _time = null;
                        });
                        _watch();
                      },
                    );
                  },
                ),
            ],
          ),
          if (_free.isEmpty)
            AppStatusChip(label: BookingStrings.noFreeTimes.tr())
          else
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (final FreeTime t in _free)
                  AppChip(
                    key: ValueKey<String>('reschedule_time_${t.startsMin}'),
                    label: clockText(t.startsMin),
                    selected: _time == t,
                    onPressed: () => setState(() => _time = t),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
