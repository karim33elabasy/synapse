import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_alert_strip.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/patients/domain/entities/alert_kind.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_profile.dart';
import 'package:synapse/features/patients/domain/rules/alert_rules.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/patients/presentation/manager/patient_alerts_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_profile_cubit.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';

/// The patient's alerts: read by everyone with `patients.alerts.view`, changed by those who
/// may also edit patients. The list stays live through [profileCubit].
Future<void> showAlertSheet(
  BuildContext context, {
  required PatientsFactory factory,
  required PatientProfileCubit profileCubit,
  required ClockService clock,
  required PatientEntity patient,
  required bool canSeeDetails,
  required bool canEdit,
  required int recheckMonths,
}) {
  return showAppSideSheet<void>(
    context,
    width: AppSizes.sheetNarrow,
    builder: (_) => MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<PatientProfileCubit>.value(value: profileCubit),
        BlocProvider<PatientAlertsCubit>(create: (_) => factory.createAlertsCubit()),
      ],
      child: AlertSheet(
        patient: patient,
        clock: clock,
        canSeeDetails: canSeeDetails,
        canEdit: canEdit,
        recheckMonths: recheckMonths,
      ),
    ),
  );
}

class AlertSheet extends StatefulWidget {
  const AlertSheet({
    required this.patient,
    required this.clock,
    required this.canSeeDetails,
    required this.canEdit,
    required this.recheckMonths,
    super.key,
  });

  final PatientEntity patient;
  final ClockService clock;
  final bool canSeeDetails;
  final bool canEdit;
  final int recheckMonths;

  @override
  State<AlertSheet> createState() => _AlertSheetState();
}

class _AlertSheetState extends State<AlertSheet> {
  final TextEditingController _text = TextEditingController();
  final TextEditingController _recheck = TextEditingController();
  DateTime? _recheckOn;
  AlertKind _kind = AlertKind.allergy;
  PatientAlert? _editing;
  bool _formOpen = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    _recheck.dispose();
    super.dispose();
  }

  DateTime get _today => ClinicTime.at(widget.clock.now(), ClinicTime.clinicZone).date;

  List<AlertKind> get _kinds => <AlertKind>[
    for (final AlertKind k in AlertStrip.order)
      if (AlertRule.canAdd(k, widget.patient.gender)) k,
  ];

  void _openForm({PatientAlert? alert}) {
    setState(() {
      _editing = alert;
      _formOpen = true;
      _error = null;
      _kind = alert?.kind ?? _kinds.first;
      _text.text = alert?.text ?? '';
      _recheckOn = alert?.recheckOn;
      _recheck.text = alert?.recheckOn == null
          ? ''
          : AppFormat.date(alert!.recheckOn!, context.locale.languageCode);
    });
  }

  void _closeForm() => setState(() {
    _formOpen = false;
    _editing = null;
    _error = null;
  });

  void _save() {
    if (!LicenceWriteScope.canWriteNow(context)) {
      return;
    }
    final PatientAlertsCubit cubit = context.read<PatientAlertsCubit>();
    final PatientAlert? editing = _editing;
    if (editing == null) {
      cubit.add(
        AddAlertParams(
          contactId: widget.patient.id,
          kind: _kind,
          text: _text.text,
          recheckOn: _recheckOn,
          isFemale: AlertRule.canAdd(AlertKind.pregnancy, widget.patient.gender),
        ),
      );
    } else {
      cubit.edit(EditAlertParams(alertId: editing.id, text: _text.text, recheckOn: _recheckOn));
    }
  }

  Future<void> _remove(PatientAlert a) async {
    final bool ok = await showAppConfirm(
      context,
      title: PatientsStrings.alertRemove.tr(),
      body: a.text,
      confirmLabel: PatientsStrings.alertRemove.tr(),
      cancelLabel: PatientsStrings.cancel.tr(),
      danger: true,
    );
    if (ok && mounted) {
      await context.read<PatientAlertsCubit>().remove(a.id);
    }
  }

  void _keep(PatientAlert a) {
    context.read<PatientAlertsCubit>().keepPregnancy(
      KeepPregnancyParams(alert: a, months: widget.recheckMonths, today: _today),
    );
  }

  void _onState(BuildContext context, PatientAlertsState state) {
    if (state is DonePatientAlertsState) {
      if (state.change != AlertChange.kept) {
        AppToast.show(
          context,
          message:
              (state.change == AlertChange.removed
                      ? PatientsStrings.alertRemovedToast
                      : PatientsStrings.alertSavedToast)
                  .tr(),
        );
      }
      _closeForm();
    } else if (state is FailurePatientAlertsState) {
      final Failure f = state.failure;
      if (f is ValidationFailure) {
        setState(() => _error = f.messageKey.tr());
      } else {
        AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
      }
    }
  }

  Widget _row(PatientAlert a, bool saving) {
    final String lang = context.locale.languageCode;
    final bool due = AlertRule.needsRecheck(a, _today);
    final bool canWrite = widget.canEdit && LicenceWriteScope.canWrite(context);
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              AppStatusChip(label: alertKindLabel(a.kind), tone: AppTone.danger),
              const Spacer(),
              if (canWrite) ...<Widget>[
                AppIconButton(
                  icon: AppIcons.edit,
                  tooltip: PatientsStrings.alertAdd.tr(),
                  onPressed: saving ? null : () => _openForm(alert: a),
                ),
                AppIconButton(
                  icon: AppIcons.close,
                  tooltip: PatientsStrings.alertRemove.tr(),
                  onPressed: saving ? null : () => _remove(a),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSizes.s8),
          Text(a.text),
          const SizedBox(height: AppSizes.s8),
          Text(PatientsStrings.alertAddedOn.tr(args: <String>[AppFormat.date(a.recordedAt, lang)])),
          if (a.recheckOn != null)
            Text(
              PatientsStrings.alertRecheckOn.tr(args: <String>[AppFormat.date(a.recheckOn!, lang)]),
            ),
          if (due && a.kind == AlertKind.pregnancy && canWrite) ...<Widget>[
            const SizedBox(height: AppSizes.s8),
            AppAlertStrip(
              message: PatientsStrings.stillPregnant.tr(),
              tone: AppAlertTone.warning,
              actionLabel: PatientsStrings.pregnancyYes.tr(),
              onAction: saving ? null : () => _keep(a),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                label: PatientsStrings.pregnancyNo.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: saving ? null : () => _remove(a),
              ),
            ),
          ] else if (due)
            Text(PatientsStrings.alertRecheckDue.tr()),
        ],
      ),
    );
  }

  Widget _form(bool saving) {
    final String lang = context.locale.languageCode;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (_editing == null) ...<Widget>[
          AppSelect<AlertKind>(
            label: PatientsStrings.alertKindLabel.tr(),
            placeholder: PatientsStrings.alertKindLabel.tr(),
            items: _kinds,
            value: _kind,
            labelOf: alertKindLabel,
            onChanged: (AlertKind? k) => setState(() => _kind = k ?? _kind),
          ),
          const SizedBox(height: AppSizes.s12),
        ],
        AppTextField(
          controller: _text,
          label: PatientsStrings.alertText.tr(),
          maxLength: AlertRule.maxText,
          autofocus: true,
          errorText: _error,
          onChanged: (_) => setState(() => _error = null),
          onSubmitted: (_) => _save(),
        ),
        const SizedBox(height: AppSizes.s12),
        AppDateField(
          controller: _recheck,
          label: PatientsStrings.alertRecheckOn.tr(args: <String>['']).trim(),
          firstDate: _today,
          lastDate: DateTime.utc(_today.year + 5),
          onDateParsed: (DateTime? d) => _recheckOn = d,
          hint: AppFormat.date(_today, lang),
        ),
        const SizedBox(height: AppSizes.s16),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            AppButton(
              label: PatientsStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: saving ? null : _closeForm,
            ),
            const SizedBox(width: AppSizes.s8),
            AppButton(
              label: PatientsStrings.editSave.tr(),
              isLoading: saving,
              onPressed: LicenceWriteScope.canWrite(context) ? _save : null,
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PatientAlertsCubit, PatientAlertsState>(
      listener: _onState,
      builder: (BuildContext context, PatientAlertsState alertsState) {
        final bool saving = alertsState is SavingPatientAlertsState;
        final StreamState<PatientProfile> profile = context.watch<PatientProfileCubit>().state;
        final List<PatientAlert> alerts = profile is SuccessStreamState<PatientProfile>
            ? profile.data.alerts
            : const <PatientAlert>[];
        final bool canWrite = widget.canEdit && LicenceWriteScope.canWrite(context);
        return AppSideSheet(
          title: PatientsStrings.alertsTitle.tr(),
          closeTooltip: PatientsStrings.close.tr(),
          onCloseRequested: () => Navigator.of(context).pop(),
          footer: canWrite && !_formOpen
              ? Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: <Widget>[
                    AppButton(
                      key: const ValueKey<String>('alert_add'),
                      label: PatientsStrings.alertAdd.tr(),
                      onPressed: () => _openForm(),
                    ),
                  ],
                )
              : null,
          child: ListView(
            children: <Widget>[
              if (!widget.canSeeDetails)
                AppAlertStrip(message: PatientsStrings.alertHiddenNote.tr())
              else if (_formOpen)
                _form(saving)
              else if (profile is FailureStreamState<PatientProfile>)
                AppAlertStrip(message: profile.failure.messageKey.tr(), tone: AppAlertTone.danger)
              else if (profile is! SuccessStreamState<PatientProfile>)
                const LinearProgressIndicator()
              else if (alerts.isEmpty)
                AppEmptyState(icon: AppIcons.info, title: PatientsStrings.alertEmptyHint.tr())
              else
                for (final PatientAlert a in alerts) _row(a, saving),
            ],
          ),
        );
      },
    );
  }
}
