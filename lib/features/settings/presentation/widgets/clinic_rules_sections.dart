import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/db/app_database.dart';
import 'package:synapse/core/region/call_reminders.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/region_defaults.dart';
import 'package:synapse/core/region/visit_settings.dart';
import 'package:synapse/core/settings/data/device_settings_datasource.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/time_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/booking/domain/rules/follow_up_policy.dart';
import 'package:synapse/features/booking/presentation/widgets/follow_up_fields.dart';
import 'package:synapse/features/booking/presentation/widgets/reason_picker.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/search/settings_anchor.dart';
import 'package:synapse/features/settings/presentation/search/settings_search_index.dart';
import 'package:synapse/features/settings/presentation/widgets/call_reminders_section.dart';
import 'package:synapse/features/settings/presentation/widgets/calling_section.dart';
import 'package:synapse/features/settings/presentation/widgets/not_here_section.dart';
import 'package:synapse/features/settings/presentation/widgets/patient_messages_section.dart';
import 'package:synapse/features/settings/presentation/widgets/web_replies_section.dart';
import 'package:synapse/features/settings/presentation/widgets/when_closed_section.dart';

/// Region and calendar, and Booking and queue (specs/004 T057). Shown only when the route provides
/// a [ClinicRulesCubit].
class ClinicRulesSections extends StatelessWidget {
  const ClinicRulesSections({super.key});

  static bool available(BuildContext context) {
    try {
      BlocProvider.of<ClinicRulesCubit>(context);
      return true;
    } on Object {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!available(context)) {
      return const SizedBox.shrink();
    }
    return BlocConsumer<ClinicRulesCubit, ClinicRulesState>(
      listenWhen: (ClinicRulesState a, ClinicRulesState b) =>
          a.saved != b.saved || (b.failure != null && a.failure != b.failure),
      listener: (BuildContext context, ClinicRulesState s) {
        if (s.failure != null) {
          AppToast.show(context, message: s.failure!.messageKey.tr(), tone: AppTone.danger);
        } else {
          AppToast.show(context, message: SettingsStrings.regionSaved.tr(), tone: AppTone.success);
        }
      },
      builder: (BuildContext context, ClinicRulesState s) {
        final ClinicRules? rules = s.rules;
        if (rules == null) {
          return const SizedBox.shrink();
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s16,
          children: <Widget>[
            SettingsAnchor(
              id: SettingsAnchors.clinicRegion,
              child: ClinicRegionSection(
                key: ValueKey<String>(
                  'region_${rules.country}_${rules.timezone}_${rules.weekStart}_${rules.use24h}_${rules.currency}',
                ),
                rules: rules,
                busy: s.busy,
              ),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicBooking,
              child: _BookingSection(rules: rules, busy: s.busy),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicWhenClosed,
              child: WhenClosedSection(
                key: ValueKey<String>('when_closed_${rules.whenClosed.value}'),
                initial: rules.whenClosed,
                busy: s.busy,
              ),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicNotHere,
              child: NotHereSection(
                key: ValueKey<String>('not_here_${rules.notHereAfter}'),
                initial: rules.notHereAfter,
                busy: s.busy,
              ),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicPatientMessages,
              child: PatientMessagesSection(
                key: ValueKey<String>('patient_whatsapp_${rules.patientWhatsapp}'),
                initial: rules.patientWhatsapp,
                busy: s.busy,
              ),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicWebReplies,
              child: WebRepliesSection(
                key: ValueKey<String>('web_replies_${rules.webReplies.toJson()}'),
                initial: rules.webReplies,
                busy: s.busy,
                readSetting: getIt.isRegistered<AppDatabase>()
                    ? LocalDeviceSettingsDatasource(db: getIt()).readValue
                    : null,
                writeSetting: getIt.isRegistered<AppDatabase>()
                    ? LocalDeviceSettingsDatasource(db: getIt()).writeValue
                    : null,
              ),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicCallReminders,
              child: CallRemindersSection(
                key: ValueKey<String>(
                  'call_reminders_${rules.callReminders.map((CallReminder r) => r.toMap()).toList()}',
                ),
                initial: rules.callReminders,
                busy: s.busy,
              ),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicVisit,
              child: _VisitSection(
                key: ValueKey<String>('visit_${rules.visit.toMap()}'),
                initial: rules.visit,
                busy: s.busy,
              ),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicFollowUp,
              child: _FollowUpSection(
                key: ValueKey<String>('follow_up_${rules.booking.toMap()['follow_up']}'),
                initial:
                    FollowUpPolicy.fromMap(
                      Map<String, dynamic>.from(rules.booking.toMap()['follow_up'] as Map),
                    ) ??
                    const FollowUpPolicy(),
                busy: s.busy,
              ),
            ),
            SettingsAnchor(
              id: SettingsAnchors.clinicCalling,
              child: CallingSection(
                key: ValueKey<String>('calling_${rules.calling.toMap()}'),
                initial: rules.calling,
                busy: s.busy,
              ),
            ),
          ],
        );
      },
    );
  }
}

// Region and calendar -------------------------------------------------------------------------

/// Country, time zone, first day of the week, clock and currency. Also the first step of the setup guide.
class ClinicRegionSection extends StatefulWidget {
  const ClinicRegionSection({required this.rules, required this.busy, super.key});

  final ClinicRules rules;
  final bool busy;

  @override
  State<ClinicRegionSection> createState() => _RegionSectionState();
}

class _RegionSectionState extends State<ClinicRegionSection> {
  late String _country;
  late String _timezone;
  late int _weekStart;
  late bool _use24h;
  late String _currency;

  static const List<String> _currencies = <String>['EGP', 'SAR', 'AED', 'KWD', 'QAR', 'BHD', 'OMR'];

  @override
  void initState() {
    super.initState();
    final ClinicRules r = widget.rules;
    _country = r.country;
    _timezone = r.timezone;
    _weekStart = r.weekStart;
    _use24h = r.use24h;
    _currency = r.currency;
  }

  List<String> get _zones => <String>{
    for (final String c in RegionDefaults.markets) RegionDefaults.forCountry(c).timezone,
    _timezone,
  }.toList();

  Future<void> _pickCountry(String code) async {
    final RegionPreset p = RegionDefaults.forCountry(code);
    final bool yes = await showAppConfirm(
      context,
      title: SettingsStrings.regionPreviewTitle.tr(),
      body: SettingsStrings.regionPreviewBody.tr(
        args: <String>[p.timezone, TimeStrings.weekday(p.weekStart).tr(), p.currency],
      ),
      confirmLabel: SettingsStrings.regionPreviewConfirm.tr(),
      cancelLabel: CommonStrings.back.tr(),
    );
    if (yes && mounted) {
      setState(() {
        _country = code;
        _timezone = p.timezone;
        _weekStart = p.weekStart;
        _currency = p.currency;
      });
    }
  }

  void _save() {
    final ClinicRules r = widget.rules;
    unawaited(
      context.read<ClinicRulesCubit>().save(<String, dynamic>{
        'country': _country,
        'timezone': _timezone,
        'week_start': _weekStart,
        'clock': _use24h ? '24h' : '12h',
        // Currency is sent only when changed: the server refuses it once prices exist.
        if (_currency != r.currency) 'currency': _currency,
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppSection(
      title: SettingsStrings.regionTitle.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.regionIntro.tr(), style: context.type.caption),
          AppSelect<String>(
            key: const ValueKey<String>('region_country'),
            label: SettingsStrings.regionCountry.tr(),
            help: SettingsStrings.infoCountry.tr(),
            description: SettingsStrings.descCountry.tr(),
            items: <String>{...RegionDefaults.markets, _country}.toList(),
            labelOf: (String c) =>
                RegionDefaults.markets.contains(c) ? 'settings.region.countries.$c'.tr() : c,
            value: _country,
            placeholder: SettingsStrings.regionCountry.tr(),
            onChanged: (String c) => unawaited(_pickCountry(c)),
          ),
          AppSelect<String>(
            key: const ValueKey<String>('region_timezone'),
            label: SettingsStrings.regionTimezone.tr(),
            help: SettingsStrings.infoTimezone.tr(),
            description: SettingsStrings.descTimezone.tr(),
            items: _zones,
            labelOf: (String z) => z,
            value: _timezone,
            placeholder: SettingsStrings.regionTimezone.tr(),
            onChanged: (String z) => setState(() => _timezone = z),
          ),
          AppSelect<int>(
            key: const ValueKey<String>('region_week_start'),
            label: SettingsStrings.regionWeekStart.tr(),
            help: SettingsStrings.infoWeekStart.tr(),
            description: SettingsStrings.descWeekStart.tr(),
            items: const <int>[6, 7, 1, 2, 3, 4, 5],
            labelOf: (int d) => TimeStrings.weekday(d).tr(),
            value: _weekStart,
            placeholder: SettingsStrings.regionWeekStart.tr(),
            onChanged: (int d) => setState(() => _weekStart = d),
          ),
          AppSegmented<bool>(
            key: const ValueKey<String>('region_clock'),
            label: SettingsStrings.regionClock.tr(),
            help: SettingsStrings.infoClock.tr(),
            description: SettingsStrings.descClock.tr(),
            value: _use24h,
            onChanged: (bool v) => setState(() => _use24h = v),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: SettingsStrings.regionClock12.tr()),
              AppSegment<bool>(value: true, label: SettingsStrings.regionClock24.tr()),
            ],
          ),
          AppSelect<String>(
            key: const ValueKey<String>('region_currency'),
            label: SettingsStrings.regionCurrency.tr(),
            help: SettingsStrings.infoCurrency.tr(),
            description: SettingsStrings.descCurrency.tr(),
            items: <String>{..._currencies, _currency}.toList(),
            labelOf: (String c) => c,
            value: _currency,
            placeholder: SettingsStrings.regionCurrency.tr(),
            onChanged: (String c) => setState(() => _currency = c),
          ),
          Text(SettingsStrings.regionCurrencyHint.tr(), style: context.type.caption),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('region_save'),
              label: SettingsStrings.regionSave.tr(),
              isLoading: widget.busy,
              onPressed: widget.busy ? null : _save,
            ),
          ),
        ],
      ),
    );
  }
}

// Visit flow -----------------------------------------------------------------------------------

/// How booking starts and what checkout asks for (specs/visit-flow Phase 4).
class _VisitSection extends StatefulWidget {
  const _VisitSection({required this.initial, required this.busy, super.key});

  final VisitSettings initial;
  final bool busy;

  @override
  State<_VisitSection> createState() => _VisitSectionState();
}

class _VisitSectionState extends State<_VisitSection> {
  late VisitSettings _v = widget.initial;

  @override
  Widget build(BuildContext context) {
    final ClinicRulesCubit cubit = context.read<ClinicRulesCubit>();
    return AppSection(
      title: SettingsStrings.visitTitle.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.visitIntro.tr(), style: context.type.caption),
          AppSegmented<BookBy>(
            key: const ValueKey<String>('visit_book_by'),
            label: SettingsStrings.visitBookBy.tr(),
            help: SettingsStrings.infoBookBy.tr(),
            description: SettingsStrings.descBookBy.tr(),
            value: _v.bookBy,
            onChanged: (BookBy b) => setState(() => _v = _v.copyWith(bookBy: b)),
            segments: <AppSegment<BookBy>>[
              AppSegment<BookBy>(value: BookBy.both, label: SettingsStrings.visitBookByBoth.tr()),
              AppSegment<BookBy>(
                value: BookBy.specialty,
                label: SettingsStrings.visitBookBySpecialty.tr(),
              ),
              AppSegment<BookBy>(
                value: BookBy.doctor,
                label: SettingsStrings.visitBookByDoctor.tr(),
              ),
            ],
          ),
          AppSegmented<DiagnosisRule>(
            key: const ValueKey<String>('visit_diagnosis'),
            label: SettingsStrings.visitDiagnosis.tr(),
            help: SettingsStrings.infoDiagnosis.tr(),
            description: SettingsStrings.descDiagnosis.tr(),
            value: _v.diagnosis,
            onChanged: (DiagnosisRule r) => setState(() => _v = _v.copyWith(diagnosis: r)),
            segments: <AppSegment<DiagnosisRule>>[
              AppSegment<DiagnosisRule>(
                value: DiagnosisRule.off,
                label: SettingsStrings.visitDxOff.tr(),
              ),
              AppSegment<DiagnosisRule>(
                value: DiagnosisRule.ask,
                label: SettingsStrings.visitDxAsk.tr(),
              ),
              AppSegment<DiagnosisRule>(
                value: DiagnosisRule.required,
                label: SettingsStrings.visitDxRequired.tr(),
              ),
            ],
          ),
          AppCheckbox(
            key: const ValueKey<String>('visit_ask_next'),
            value: _v.askNextAppointment,
            label: SettingsStrings.visitAskNext.tr(),
            help: SettingsStrings.infoAskNext.tr(),
            description: SettingsStrings.descAskNext.tr(),
            onChanged: (bool? on) =>
                setState(() => _v = _v.copyWith(askNextAppointment: on ?? false)),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('visit_save'),
              label: SettingsStrings.visitSave.tr(),
              isLoading: widget.busy,
              onPressed: widget.busy || _v == widget.initial
                  ? null
                  : () => unawaited(cubit.save(<String, dynamic>{'visit': _v.toMap()})),
            ),
          ),
        ],
      ),
    );
  }
}

// Follow-up visits ----------------------------------------------------------------------------

/// The clinic's follow-up rule: every specialty and doctor without its own rule uses it (doctor →
/// specialty → clinic, the first one set wins).
class _FollowUpSection extends StatefulWidget {
  const _FollowUpSection({required this.initial, required this.busy, super.key});

  final FollowUpPolicy initial;
  final bool busy;

  @override
  State<_FollowUpSection> createState() => _FollowUpSectionState();
}

class _FollowUpSectionState extends State<_FollowUpSection> {
  late FollowUpPolicy _p = widget.initial;
  bool _valid = true;

  @override
  Widget build(BuildContext context) {
    final ClinicRulesCubit cubit = context.read<ClinicRulesCubit>();
    return AppSection(
      title: SettingsStrings.followUpTitle.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.followUpIntro.tr(), style: context.type.caption),
          FollowUpFields(
            initial: widget.initial,
            enabled: !widget.busy,
            reducedInfo: SettingsStrings.followUpReducedClinic.tr(),
            fullInfo: SettingsStrings.followUpFullClinic.tr(),
            onChanged: (FollowUpPolicy? p, {required bool valid}) => setState(() {
              _p = p ?? const FollowUpPolicy();
              _valid = valid;
            }),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('follow_up_save'),
              label: SettingsStrings.visitSave.tr(),
              isLoading: widget.busy,
              onPressed: widget.busy || !_valid || _p == widget.initial
                  ? null
                  : () => unawaited(
                      cubit.save(<String, dynamic>{
                        'booking': <String, dynamic>{'follow_up': _p.toMap()},
                      }),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

// Booking and queue ---------------------------------------------------------------------------

class _BookingSection extends StatelessWidget {
  const _BookingSection({required this.rules, required this.busy});

  final ClinicRules rules;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final ClinicRulesCubit cubit = context.read<ClinicRulesCubit>();
    return AppSection(
      title: SettingsStrings.bookingTitle.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          Text(SettingsStrings.bookingIntro.tr(), style: context.type.caption),
          ReasonListEditor(
            key: ValueKey<String>(
              'move_${rules.moveReasons.map((Reason r) => r.toMap()).toList()}',
            ),
            title: SettingsStrings.reasonsMove.tr(),
            help: SettingsStrings.infoReasonsMove.tr(),
            description: SettingsStrings.descReasonsMove.tr(),
            list: 'move',
            initial: rules.moveReasons,
            onSave: (List<Reason> l) => cubit.save(<String, dynamic>{
              'reasons': <String, dynamic>{
                'move': <Map<String, dynamic>>[for (final Reason r in l) r.toMap()],
                'cancel': <Map<String, dynamic>>[
                  for (final Reason r in rules.cancelReasons) r.toMap(),
                ],
              },
            }),
          ),
          ReasonListEditor(
            key: ValueKey<String>(
              'cancel_${rules.cancelReasons.map((Reason r) => r.toMap()).toList()}',
            ),
            title: SettingsStrings.reasonsCancel.tr(),
            help: SettingsStrings.infoReasonsCancel.tr(),
            description: SettingsStrings.descReasonsCancel.tr(),
            list: 'cancel',
            initial: rules.cancelReasons,
            onSave: (List<Reason> l) => cubit.save(<String, dynamic>{
              'reasons': <String, dynamic>{
                'move': <Map<String, dynamic>>[for (final Reason r in rules.moveReasons) r.toMap()],
                'cancel': <Map<String, dynamic>>[for (final Reason r in l) r.toMap()],
              },
            }),
          ),
        ],
      ),
    );
  }
}

/// One owner-edited reason list: add (Arabic and English), rename, reorder and hide.
class ReasonListEditor extends StatefulWidget {
  const ReasonListEditor({
    required this.title,
    required this.list,
    required this.initial,
    required this.onSave,
    this.help,
    this.description,
    super.key,
  });

  final String title;

  /// The explanation behind the info icon after the title.
  final String? help;

  /// The always-visible line under the title: where these reasons are offered.
  final String? description;
  final String list;
  final List<Reason> initial;
  final Future<void> Function(List<Reason> reasons) onSave;

  @override
  State<ReasonListEditor> createState() => _ReasonListEditorState();
}

class _ReasonListEditorState extends State<ReasonListEditor> {
  late List<Reason> _items;

  @override
  void initState() {
    super.initState();
    _items = <Reason>[...widget.initial];
  }

  Future<Map<String, String>?> _texts(Map<String, String> initial) async {
    final TextEditingController ar = TextEditingController(text: initial['ar'] ?? '');
    final TextEditingController en = TextEditingController(text: initial['en'] ?? '');
    final bool? ok = await showDialog<bool>(
      context: context,
      barrierColor: context.colors.scrim,
      builder: (BuildContext d) => AppDialog(
        title: SettingsStrings.reasonAdd.tr(),
        body: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSizes.s12,
          children: <Widget>[
            AppTextField(
              key: const ValueKey<String>('reason_ar'),
              controller: ar,
              label: SettingsStrings.reasonArabic.tr(),
              maxLength: 60,
              autofocus: true,
            ),
            AppTextField(
              key: const ValueKey<String>('reason_en'),
              controller: en,
              label: SettingsStrings.reasonEnglish.tr(),
              maxLength: 60,
              ltr: true,
            ),
          ],
        ),
        actions: <Widget>[
          AppButton(
            label: CommonStrings.back.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(d).pop(false),
          ),
          AppButton(
            key: const ValueKey<String>('reason_ok'),
            label: SettingsStrings.regionSave.tr(),
            onPressed: () => Navigator.of(d).pop(true),
          ),
        ],
      ),
    );
    final String a = ar.text.trim();
    final String e = en.text.trim();
    ar.dispose();
    en.dispose();
    if (ok != true) {
      return null;
    }
    if (a.isEmpty || e.isEmpty || a.length > 60 || e.length > 60) {
      if (mounted) {
        AppToast.show(context, message: SettingsStrings.reasonTooLong.tr(), tone: AppTone.danger);
      }
      return null;
    }
    return <String, String>{'ar': a, 'en': e};
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppInfoLabel(
              label: widget.title,
              help: widget.help,
              description: widget.description,
              style: context.type.subtitle,
            ),
          ),
          Text(SettingsStrings.reasonDragHint.tr(), style: context.type.caption),
          ReorderableListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            buildDefaultDragHandles: false,
            itemCount: _items.length,
            onReorderItem: (int from, int to) => setState(() {
              final Reason r = _items.removeAt(from);
              _items.insert(to, r);
            }),
            itemBuilder: (BuildContext context, int i) => Row(
              key: ValueKey<String>('reason_row_${widget.list}_${_items[i].code}'),
              spacing: AppSizes.s8,
              children: <Widget>[
                ReorderableDragStartListener(
                  index: i,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.grab,
                    child: Padding(
                      padding: const EdgeInsets.all(AppSizes.s4),
                      child: Icon(AppIcons.dragHandle, size: 18, color: context.colors.textMuted),
                    ),
                  ),
                ),
                Expanded(
                  child: AppCheckbox(
                    key: ValueKey<String>('reason_${widget.list}_${_items[i].code}'),
                    value: !_items[i].hidden,
                    label: reasonText(_items[i], widget.list, lang),
                    onChanged: (bool? v) => setState(() {
                      final Reason r = _items[i];
                      _items[i] = Reason(code: r.code, text: r.text, hidden: !(v ?? true));
                    }),
                  ),
                ),
                if (_items[i].isCustom)
                  AppButton(
                    label: SettingsStrings.reasonRename.tr(),
                    variant: AppButtonVariant.ghost,
                    onPressed: () async {
                      final Reason r = _items[i];
                      final Map<String, String>? t = await _texts(r.text);
                      if (t != null) {
                        setState(() => _items[i] = Reason(code: r.code, text: t, hidden: r.hidden));
                      }
                    },
                  ),
              ],
            ),
          ),
          Wrap(
            spacing: AppSizes.s8,
            alignment: WrapAlignment.end,
            children: <Widget>[
              AppButton(
                key: ValueKey<String>('reason_add_${widget.list}'),
                label: SettingsStrings.reasonAdd.tr(),
                variant: AppButtonVariant.soft,
                onPressed: () async {
                  final Map<String, String>? t = await _texts(const <String, String>{});
                  if (t != null) {
                    final String code =
                        'c_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';
                    setState(() => _items.add(Reason(code: code, text: t)));
                  }
                },
              ),
              AppButton(
                key: ValueKey<String>('reasons_save_${widget.list}'),
                label: SettingsStrings.reasonsSave.tr(),
                onPressed: () => unawaited(widget.onSave(_items)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
