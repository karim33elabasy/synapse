import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/licence/presentation/widgets/licence_write_scope.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/presentation/widgets/patient_diagnoses_section.dart';
import 'package:synapse/features/billing/presentation/widgets/patient_money_section.dart';
import 'package:synapse/features/booking/presentation/widgets/patient_appointments_section.dart';
import 'package:synapse/features/instalments/presentation/instalment_widgets.dart';
import 'package:synapse/features/instalments/presentation/plan_earning_slot.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_access.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_cubit.dart';
import 'package:synapse/features/patient_files/presentation/patient_files_section.dart';
import 'package:synapse/features/patients/domain/entities/patient_alert.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_profile.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/domain/entities/payer.dart';
import 'package:synapse/features/patients/domain/rules/alert_rules.dart';
import 'package:synapse/features/patients/presentation/manager/came_from_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/patient_profile_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/person_crm_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/timeline_cubit.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/add_family_member_sheet.dart';
import 'package:synapse/features/patients/presentation/widgets/alert_sheet.dart';
import 'package:synapse/features/patients/presentation/widgets/came_from_section.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_sheet.dart';
import 'package:synapse/features/patients/presentation/widgets/family_panel.dart';
import 'package:synapse/features/patients/presentation/widgets/journeys_section.dart';
import 'package:synapse/features/patients/presentation/widgets/merge_patients_dialog.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_ads_share.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_consent_section.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_details_section.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_flows_section.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_header.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_messages_section.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_payer_section.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_profile_strip.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_reach.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_side_sections.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_timeline.dart';
import 'package:synapse/features/patients/presentation/widgets/person_card.dart';
import 'package:synapse/features/patients/presentation/widgets/person_crm_panel.dart';
import 'package:synapse/features/sync_issues/presentation/record_not_saved.dart';
import 'package:synapse/features/tags/domain/entities/computed_tags.dart';
import 'package:synapse/features/tags/presentation/manager/person_tags_cubit.dart';
import 'package:synapse/features/tags/presentation/widgets/person_tags_section.dart';
import 'package:synapse/features/treatment_plans/domain/treatment_plan.dart';
import 'package:synapse/features/treatment_plans/presentation/treatment_plans_cubit.dart';
import 'package:synapse/features/treatment_plans/presentation/treatment_plans_section.dart';

/// A patient's file: who they are, their details, family and history. One primary
/// action: Edit.
class PatientProfileScreen extends StatefulWidget {
  const PatientProfileScreen({
    required this.patientId,
    this.canSeeAlerts = false,
    this.canEditAlerts = false,
    this.canTag = false,
    this.canMerge = false,
    this.canPlan = false,
    this.canFiles = false,
    this.canCreate = false,
    this.canManagePayers = false,
    this.payerKinds = const <PayerKind>[],
    this.canViewAudit = false,
    this.recheckMonths = 10,
    this.hijri = false,
    this.idPolicy,
    this.mergedFromCode,
    super.key,
  });

  final String patientId;

  /// Set when the user opened a merged file and was sent here, its root (query `from`).
  final String? mergedFromCode;

  /// May read alert text; without it the strip shows kind words only.
  final bool canSeeAlerts;
  final bool canEditAlerts;

  /// May put tags on people and take them off (`tags.manage` or `patients.edit`).
  final bool canTag;

  /// May merge this file into another (permission `patients.merge`).
  final bool canMerge;

  /// May propose and record treatment plans (`visits.record`).
  final bool canPlan;

  /// May add and remove the person's files (patients.edit or visits.record; specs/031 W-12).
  final bool canFiles;

  /// May register a new patient from the family sheet (permission `patients.create`).
  final bool canCreate;

  /// May add a payer to the clinic list (`settings.clinic`).
  final bool canManagePayers;
  final List<PayerKind> payerKinds;

  /// May see audit rows in the timeline (permission `admin.view_audit_log`).
  final bool canViewAudit;

  /// Clinic setting `pregnancy_recheck_months`.
  final int recheckMonths;

  /// Clinic rule: show the Umm al-Qura date under Gregorian dates.
  final bool hijri;

  /// Clinic national-ID rule for the edit sheet.
  final NationalIdPolicy? idPolicy;

  @override
  State<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends State<PatientProfileScreen> {
  /// The "Still pregnant?" prompt shows once per profile open.
  bool _recheckAsked = false;

  /// A merged id redirects once to its root.
  bool _redirected = false;

  /// The patient's tags (specs/016 US3), when the route sets tags up.
  PersonTagsCubit? _tags;

  @override
  void initState() {
    super.initState();
    _watch();
  }

  @override
  void didUpdateWidget(PatientProfileScreen old) {
    super.didUpdateWidget(old);
    if (old.patientId != widget.patientId) {
      _recheckAsked = false;
      _watch();
    }
  }

  @override
  void dispose() {
    _tags?.close();
    super.dispose();
  }

  void _watch() {
    _tags?.close();
    _tags = _maybeFactory()?.createPersonTagsCubit?.call(widget.patientId)?..start();
    context.read<WatchPatientCubit>().watch(widget.patientId);
    context.read<WatchFamilyCubit>().watch(widget.patientId);
    context.read<WatchFamilyBalancesCubit>().watch(widget.patientId);
    context.read<WatchHistoryCubit>().watch(widget.patientId);
    context.read<PatientProfileCubit>().watch(widget.patientId);
    context.read<TimelineCubit>().load(patientId: widget.patientId, withAudit: widget.canViewAudit);
    _maybeCameFrom()?.watch(widget.patientId);
    maybePatientReach(context)?.watch(widget.patientId);
  }

  PatientsFactory? _maybeFactory() {
    try {
      return context.read<PatientsFactory>();
    } on Object {
      return null;
    }
  }

  CameFromCubit? _maybeCameFrom() {
    try {
      return context.read<CameFromCubit>();
    } on Object {
      return null;
    }
  }

  Future<void> _addTag() async {
    final PersonTagsCubit? tags = _tags;
    if (tags == null || !widget.canTag || !LicenceWriteScope.canWriteNow(context)) {
      return;
    }
    await addPersonTag(context, tags);
  }

  Future<void> _addFamily() async {
    if (!widget.canEditAlerts || !LicenceWriteScope.canWriteNow(context)) {
      return;
    }
    await showAddFamilyMemberSheet(
      context,
      factory: context.read<PatientsFactory>(),
      patientId: widget.patientId,
      canCreate: widget.canCreate,
    );
  }

  Future<void> _openAlerts(PatientEntity patient) async {
    await showAlertSheet(
      context,
      factory: context.read<PatientsFactory>(),
      profileCubit: context.read<PatientProfileCubit>(),
      clock: context.read<ClockService>(),
      patient: patient,
      canSeeDetails: widget.canSeeAlerts,
      canEdit: widget.canEditAlerts,
      recheckMonths: widget.recheckMonths,
    );
  }

  /// Opens the alert sheet once when a pregnancy is due a re-check, so the desk asks.
  void _askRecheck(PatientEntity p, List<PatientAlert> alerts) {
    if (_recheckAsked || !widget.canEditAlerts || !widget.canSeeAlerts) {
      return;
    }
    final DateTime today = ClinicTime.at(
      context.read<ClockService>().now(),
      ClinicTime.clinicZone,
    ).date;
    if (!alerts.any((PatientAlert a) => AlertRule.needsRecheck(a, today))) {
      return;
    }
    _recheckAsked = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && LicenceWriteScope.canWriteNow(context)) {
        _openAlerts(p);
      }
    });
  }

  Widget _alertStrip(PatientEntity p) {
    final StreamState<PatientProfile> ps = context.watch<PatientProfileCubit>().state;
    final List<PatientAlert> alerts = ps is SuccessStreamState<PatientProfile>
        ? ps.data.alerts
        : const <PatientAlert>[];
    _askRecheck(p, alerts);
    final AlertStrip strip = AlertStrip.of(
      alerts: alerts,
      alertKinds: p.alertKinds,
      canSeeDetails: widget.canSeeAlerts,
    );
    if (strip.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      child: PatientAlertStrip(strip: strip, onView: () => _openAlerts(p)),
    );
  }

  Future<void> _merge([PatientSummaryEntity? other]) async {
    if (!LicenceWriteScope.canWriteNow(context)) {
      return;
    }
    final GoRouter router = GoRouter.of(context);
    final String? survivor = await showMergePatientsSheet(
      context,
      factory: context.read<PatientsFactory>(),
      patientId: widget.patientId,
      other: other,
    );
    if (survivor != null && mounted) {
      router.go(AppRoutes.patient(survivor));
    }
  }

  /// Opening a merged id opens the root, which names the code the user opened.
  void _redirectIfMerged(PatientEntity p) {
    if (_redirected || !p.isMerged || p.mergedIntoId == null) {
      return;
    }
    _redirected = true;
    final GoRouter router = GoRouter.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        router.go(AppRoutes.patientFromMerged(p.mergedIntoId!, p.code));
      }
    });
  }

  Widget _mergedBanner(PatientEntity p) {
    final String? from = widget.mergedFromCode;
    if (!p.isMerged && from != null && from.isNotEmpty) {
      return Padding(
        key: const ValueKey<String>('profile_redirected_from'),
        padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
        child: Text(PatientsStrings.mergeRedirectedFrom.tr(args: <String>[from])),
      );
    }
    if (!p.isMerged) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s12),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(PatientsStrings.mergedBanner.tr())),
          const SizedBox(width: AppSizes.s8),
          AppButton(
            key: const ValueKey<String>('profile_open_survivor'),
            label: PatientsStrings.mergeOpenSurvivor.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => context.go(AppRoutes.patient(p.mergedIntoId!)),
          ),
        ],
      ),
    );
  }

  /// The person model (specs/031): stage by hand, "who is this?", numbers and the people on them.
  Widget _personCrm(PatientEntity p) {
    final PatientsFactory? f = _maybeFactory();
    final PersonCrmCubit Function()? crm = f?.createPersonCrmCubit;
    final PhonePeopleCubit Function()? people = f?.createPhonePeopleCubit;
    if (crm == null || people == null) {
      return const SizedBox.shrink();
    }
    return PersonCrmPanel(
      key: ValueKey<String>('person_crm_${p.id}'),
      patient: p,
      createCrm: crm,
      createPeople: people,
      canEdit: widget.canEditAlerts && LicenceWriteScope.canWrite(context),
      onMerge: widget.canMerge ? _merge : null,
    );
  }

  Future<void> _edit(PatientEntity patient) async {
    final GoRouter router = GoRouter.of(context);
    final EditSheetResult? result = await showEditPatientSheet(
      context,
      factory: context.read<PatientsFactory>(),
      clock: context.read<ClockService>(),
      patient: patient,
      idPolicy: widget.idPolicy,
      canMerge: widget.canMerge,
    );
    if (!mounted || result == null) {
      return;
    }
    if (result.existingPatientId != null) {
      router.go(AppRoutes.patient(result.existingPatientId!));
      return;
    }
    AppToast.show(
      context,
      message: PatientsStrings.editSavedToast.tr(
        namedArgs: <String, String>{'name': result.patient!.fullName},
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WatchPatientCubit, StreamState<PatientEntity>>(
      builder: (BuildContext context, StreamState<PatientEntity> state) {
        if (state is FailureStreamState<PatientEntity>) {
          if (state.failure is NotFoundFailure) {
            return AppEmptyState(
              icon: AppIcons.search,
              title: PatientsStrings.profileNotFound.tr(),
              action: AppButton(
                label: PatientsStrings.profileBack.tr(),
                variant: AppButtonVariant.secondary,
                onPressed: () => context.go(AppRoutes.patients),
              ),
            );
          }
          return AppErrorState(
            message: state.failure.messageKey.tr(),
            retryLabel: ErrorStrings.tryAgain.tr(),
            onRetry: _watch,
          );
        }
        if (state is! SuccessStreamState<PatientEntity>) {
          return const AppSkeleton(rows: 4);
        }
        final PatientEntity p = state.data;
        _redirectIfMerged(p);
        final bool wide = MediaQuery.sizeOf(context).width >= AppSizes.bpDesktop;
        // Review A item 13: two columns of similar height («the person» and «now and next»), every
        // section as wide as its column, then the history full width under both.
        final Widget details = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PatientDetailsSection(patient: p, hijri: widget.hijri),
            PatientPayerSection(
              patientId: p.id,
              memberNo: p.payerMemberNo,
              payerKinds: widget.payerKinds,
              canEdit: widget.canEditAlerts,
              canAddPayer: widget.canManagePayers,
            ),
            FamilyPanel(patientId: p.id, onAdd: widget.canEditAlerts ? _addFamily : null),
            PatientDiagnosesSection(contactId: p.id),
            PatientMoneySection(contactId: p.id),
            PatientInstalmentsSection(contactId: p.id),
          ],
        );
        final Widget side = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            PatientAppointmentsSection(
              patient: PatientSummaryEntity(
                id: p.id,
                code: p.code,
                fullName: p.fullName,
                phone: p.phone,
                updatedAt: p.updatedAt,
                birthDate: p.birthDate,
              ),
            ),
            PatientMessagesSection(phone: p.phone),
            PatientDoNotMessageSection(canEdit: widget.canEditAlerts),
            PatientConsentSection(
              patientId: p.id,
              phones: <String>[p.phone, if (p.phone2 != null) p.phone2!],
              email: p.email,
              canEdit: widget.canEditAlerts,
            ),
            PatientAdsShareSection(canWrite: LicenceWriteScope.canWrite(context)),
            const CameFromSection(),
            if (_maybeFactory()?.createTreatmentPlansCubit
                case final TreatmentPlansCubit Function() create)
              TreatmentPlansSection(
                key: ValueKey<String>('plans_${p.id}'),
                contactId: p.id,
                create: create,
                canEdit: widget.canPlan && LicenceWriteScope.canWrite(context),
                money: (TreatmentPlan plan, Future<void> Function()? accept) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    PlanInstalmentsSlot(
                      contactId: p.id,
                      planId: plan.id,
                      estimateMinor: plan.totalMinor,
                      open: plan.status.isOpen,
                      onAgreed: accept,
                    ),
                    // specs/032 §E: how the doctor earns on this plan.
                    PlanEarningSlot(planId: plan.id),
                  ],
                ),
              ),
            if (_maybeFactory()?.createPatientFilesCubit
                case final PatientFilesCubit Function() create
                when PatientFilesAccess.canRead(context))
              PatientFilesSection(
                key: ValueKey<String>('files_${p.id}'),
                contactId: p.id,
                create: create,
                canEdit: widget.canFiles && LicenceWriteScope.canWrite(context),
              ),
            PatientJourneysSection(contactId: p.id, canEdit: widget.canEditAlerts),
            PatientFlowsSection(personName: p.fullName),
          ],
        );
        final List<Widget> history = <Widget>[
          const SizedBox(height: AppSizes.s16),
          const PatientHistorySection(),
          const SizedBox(height: AppSizes.s16),
          PatientTimeline(hijri: widget.hijri),
        ];
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.escape): () => context.go(AppRoutes.patients),
            const SingleActivator(LogicalKeyboardKey.keyF, control: true, shift: true): _addFamily,
            const SingleActivator(LogicalKeyboardKey.keyT, control: true): _addTag,
            const SingleActivator(LogicalKeyboardKey.keyA, control: true, shift: true): () =>
                _openAlerts(p),
          },
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PatientHeader(
                  patient: p,
                  onEdit: () => _edit(p),
                  nameTrailing: const PatientTemperatureChip(),
                  phoneTrailing: PatientWhatsappChip(canEdit: widget.canEditAlerts),
                ),
                RecordNotSaved(recordIds: <String>{p.id}, patientCode: p.code),
                if (_tags != null)
                  BlocProvider<PersonTagsCubit>.value(
                    value: _tags!,
                    child: Padding(
                      padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
                      child: PersonTagsSection(
                        canEdit: widget.canTag && LicenceWriteScope.canWrite(context),
                        hiddenRuleKeys: ComputedTags.hiddenOnProfile,
                      ),
                    ),
                  ),
                _mergedBanner(p),
                if (!p.isMerged) _personCrm(p),
                if (widget.canMerge && !p.isMerged && LicenceWriteScope.canWrite(context))
                  Padding(
                    padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppButton(
                        key: const ValueKey<String>('profile_merge'),
                        label: PatientsStrings.mergeAction.tr(),
                        variant: AppButtonVariant.secondary,
                        onPressed: _merge,
                      ),
                    ),
                  ),
                _alertStrip(p),
                const PatientProfileStrip(),
                // specs/031 section 7: the 360 card (next step, quick actions, where they came from).
                if (!p.isMerged)
                  PersonCard(
                    key: ValueKey<String>('person_card_${p.id}'),
                    contactId: p.id,
                    canEdit: widget.canEditAlerts,
                    canAddFiles: widget.canFiles,
                  ),
                const SizedBox(height: AppSizes.s16),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(child: details),
                      const SizedBox(width: AppSizes.s16),
                      Expanded(child: side),
                    ],
                  )
                else ...<Widget>[details, const SizedBox(height: AppSizes.s16), side],
                ...history,
              ],
            ),
          ),
        );
      },
    );
  }
}
