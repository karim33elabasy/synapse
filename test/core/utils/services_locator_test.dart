import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/alerts/domain/alerts_repo.dart';
import 'package:synapse/core/alerts/domain/alerts_usecases.dart';
import 'package:synapse/core/approvals/domain/usecases/approvals_usecases.dart';
import 'package:synapse/core/auth/data/session_identity.dart';
import 'package:synapse/core/auth/domain/repo/device_repo.dart';
import 'package:synapse/core/auth/domain/repo/session_repo.dart';
import 'package:synapse/core/auth/domain/usecases/device_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/idle_lock_usecases.dart';
import 'package:synapse/core/auth/domain/usecases/session_usecases.dart';
import 'package:synapse/core/auth/temporary_identity.dart';
import 'package:synapse/core/documents/logo_cache.dart';
import 'package:synapse/core/licence/data/licence_write_guard.dart';
import 'package:synapse/core/licence/domain/licence_recheck.dart';
import 'package:synapse/core/licence/domain/licence_repository.dart';
import 'package:synapse/core/licence/domain/trusted_clock.dart';
import 'package:synapse/core/licence/domain/usecases/record_server_contact.dart';
import 'package:synapse/core/licence/domain/usecases/tick_trusted_clock.dart';
import 'package:synapse/core/licence/domain/usecases/watch_licence.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/region/clinic_rules_usecases.dart';
import 'package:synapse/core/region/policy_repository.dart';
import 'package:synapse/core/settings/domain/device_settings_repo.dart';
import 'package:synapse/core/settings/domain/theme_usecases.dart';
import 'package:synapse/core/utils/numbering_service.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/audit/data/audit_local.dart';
import 'package:synapse/features/audit/domain/usecases/audit_usecases.dart';
import 'package:synapse/features/billing/domain/usecases/billing_usecases.dart';
import 'package:synapse/features/booking/domain/usecases/booking_usecases.dart';
import 'package:synapse/features/cash/domain/usecases/cash_usecases.dart';
import 'package:synapse/features/catalog/domain/repo/catalog_repo.dart';
import 'package:synapse/features/catalog/domain/repo/preset_repo.dart';
import 'package:synapse/features/catalog/domain/usecases/catalog_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/manage_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/price_usecases.dart';
import 'package:synapse/features/catalog/domain/usecases/resolve_price_usecase.dart';
import 'package:synapse/features/catalog/domain/usecases/set_branch_price_usecase.dart';
import 'package:synapse/features/conflicts/domain/conflicts_repository.dart';
import 'package:synapse/features/desk/domain/desk_repository.dart';
import 'package:synapse/features/dev_gallery/domain/repo/sample_data_repo.dart';
import 'package:synapse/features/dev_gallery/domain/usecases/sample_data_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/day_week_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';
import 'package:synapse/features/guide/domain/guide_usecases.dart';
import 'package:synapse/features/guide/domain/today_usecases.dart';
import 'package:synapse/features/patients/domain/repo/merge_repo.dart';
import 'package:synapse/features/patients/domain/repo/patients_repo.dart';
import 'package:synapse/features/patients/domain/repo/profile_repo.dart';
import 'package:synapse/features/patients/domain/usecases/family_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/find_patients_by_phone_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/merge_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/profile_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/register_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/update_patient_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_profile_usecase.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patient_usecases.dart';
import 'package:synapse/features/patients/domain/usecases/watch_patients_usecase.dart';
import 'package:synapse/features/queue/domain/usecases/queue_usecases.dart';
import 'package:synapse/features/roles/domain/usecases/roles_usecases.dart';
import 'package:synapse/features/setup/domain/setup_usecases.dart';
import 'package:synapse/features/tags/domain/repo/tags_repo.dart';
import 'package:synapse/features/tags/domain/usecases/tags_usecases.dart';

import '../../helpers/in_memory_secure_store.dart';
import '../../helpers/test_database.dart';

/// The real registrations, with a real database. Every dependency the app asks for at
/// start-up and on its screens must be resolvable; a missing registration only shows when
/// that object is first built, so this test builds them all.
void main() {
  late TestDatabase t;

  setUp(() async => t = await TestDatabase.open());
  tearDown(() async {
    await getIt.reset();
    await t.dispose();
  });

  test('every registered dependency can be created', () {
    registerDependencies(
      database: t.db,
      clock: t.clock,
      identity: SessionIdentity(practiceFallback: const TemporaryIdentity()),
      secureStore: InMemorySecureStore(),
    );
    final List<Object> built = <Object>[
      getIt<NumberingService>(),
      getIt<DeviceRepo>(),
      getIt<SessionRepo>(),
      getIt<CatalogRepo>(),
      getIt<PresetRepo>(),
      getIt<WatchServicesUsecase>(),
      getIt<ApplyPresetUsecase>(),
      getIt<WatchRegistrationUsecase>(),
      getIt<FetchBranchesUsecase>(),
      getIt<RegisterDeviceUsecase>(),
      getIt<HasPracticeDataUsecase>(),
      getIt<SignInUsecase>(),
      getIt<DiscardSignInUsecase>(),
      getIt<WatchSignedInMembersUsecase>(),
      getIt<SetPinUsecase>(),
      getIt<UnlockUsecase>(),
      getIt<ChangeOwnPasswordUsecase>(),
      getIt<WatchIdleLockMinutesUsecase>(),
      getIt<SignOutOfThisPcUsecase>(),
      getIt<DeviceSettingsRepo>(),
      getIt<WatchThemeModeUsecase>(),
      getIt<SetThemeModeUsecase>(),
      getIt<AlertsRepo>(),
      getIt<WatchAlertsUsecase>(),
      getIt<RaiseAlertUsecase>(),
      getIt<MarkAlertsReadUsecase>(),
      getIt<SampleDataRepo>(),
      getIt<LoadSamplePatientsUsecase>(),
      getIt<ClearSamplePatientsUsecase>(),
      getIt<PatientsRepo>(),
      getIt<WatchPatientsUsecase>(),
      getIt<WatchPatientUsecase>(),
      getIt<WatchFamilyMembersUsecase>(),
      getIt<WatchFamilyBalancesUsecase>(),
      getIt<WatchPatientHistoryUsecase>(),
      getIt<FindPatientsByPhoneUsecase>(),
      getIt<RegisterPatientUsecase>(),
      getIt<UpdatePatientUsecase>(),
      // slice 009 patients
      getIt<ProfileRepo>(),
      getIt<MergeRepo>(),
      getIt<PreviewMergeUsecase>(),
      getIt<MergePatientsUsecase>(),
      getIt<WatchPatientAlertsUsecase>(),
      getIt<WatchPayerUsecase>(),
      getIt<WatchPayersUsecase>(),
      getIt<WatchConsentsUsecase>(),
      getIt<AddAlertUsecase>(),
      getIt<EditAlertUsecase>(),
      getIt<RemoveAlertUsecase>(),
      getIt<KeepPregnancyUsecase>(),
      getIt<SetPayerUsecase>(),
      getIt<SetConsentUsecase>(),
      getIt<WatchPatientProfileUsecase>(),
      // specs/016 US3 tags
      getIt<TagsRepo>(),
      getIt<WatchTagCatalogueUsecase>(),
      getIt<WatchPersonTagsUsecase>(),
      getIt<TagPersonUsecase>(),
      getIt<UntagPersonUsecase>(),
      getIt<SaveTagUsecase>(),
      getIt<SetTagArchivedUsecase>(),
      getIt<LoadTagSpecialtiesUsecase>(),
      getIt<JoinFamilyUsecase>(),
      getIt<LeaveFamilyUsecase>(),
      getIt<SetGuardianUsecase>(),
    ];
    expect(built, everyElement(isNotNull));
  });

  test('every catalog and doctor use case can be created (slice 003)', () {
    registerDependencies(
      database: t.db,
      clock: t.clock,
      identity: SessionIdentity(practiceFallback: const TemporaryIdentity()),
      secureStore: InMemorySecureStore(),
    );
    final List<Object> built = <Object>[
      getIt<ApplyBulkChangeUsecase>(),
      getIt<ApplyPresetUsecase>(),
      getIt<CopyPeriodUsecase>(),
      getIt<EndPeriodUsecase>(),
      getIt<LoadPresetUsecase>(),
      getIt<PlanBulkChangeUsecase>(),
      getIt<ResolvePriceUsecase>(),
      getIt<SaveDatedScheduleUsecase>(),
      getIt<SaveDepartmentUsecase>(),
      getIt<SaveDoctorUsecase>(),
      getIt<SavePeriodUsecase>(),
      getIt<SaveServiceUsecase>(),
      getIt<SetBranchPriceUsecase>(),
      getIt<SetClinicPriceUsecase>(),
      getIt<SetDepartmentActiveUsecase>(),
      getIt<SetDepartmentFollowUpUsecase>(),
      getIt<SetDoctorActiveUsecase>(),
      getIt<SetDoctorPriceUsecase>(),
      getIt<SetServiceActiveUsecase>(),
      getIt<SetServiceRuleUsecase>(),
      getIt<WatchAllServiceRulesUsecase>(),
      getIt<WatchBranchWeekUsecase>(),
      getIt<WatchBranchesUsecase>(),
      getIt<WatchClinicCalendarUsecase>(),
      getIt<WatchClinicCurrencyUsecase>(),
      getIt<WatchDepartmentsUsecase>(),
      getIt<WatchDoctorUsecase>(),
      getIt<WatchDoctorsUsecase>(),
      getIt<WatchItemPricesUsecase>(),
      getIt<WatchNeedingPriceCountUsecase>(),
      getIt<WatchOfferedServicesUsecase>(),
      getIt<WatchOwnPricesUsecase>(),
      getIt<WatchPeriodsUsecase>(),
      getIt<WatchPriceHistoryUsecase>(),
      getIt<WatchSchedulesUsecase>(),
      getIt<WatchServicesUsecase>(),
      getIt<WatchTodayUsecase>(),
    ];
    expect(built, everyElement(isNotNull));
  });

  test('every booking and queue use case can be created (slice 004)', () {
    registerDependencies(
      database: t.db,
      clock: t.clock,
      identity: SessionIdentity(practiceFallback: const TemporaryIdentity()),
      secureStore: InMemorySecureStore(),
    );
    final List<Object> built = <Object>[
      getIt<WatchClinicRulesUsecase>(),
      getIt<SaveClinicRulesUsecase>(),
      getIt<WatchBookingSettingsUsecase>(),
      getIt<WatchFreeTimesUsecase>(),
      getIt<WatchDoctorHoursUsecase>(),
      getIt<AdviseVisitKindUsecase>(),
      getIt<LoadCheckoutFollowUpUsecase>(),
      getIt<BookAppointmentUsecase>(),
      getIt<RescheduleAppointmentUsecase>(),
      getIt<CancelAppointmentUsecase>(),
      getIt<MarkNoShowUsecase>(),
      getIt<RecordConfirmCallUsecase>(),
      getIt<WatchDayCalendarUsecase>(),
      getIt<WatchDoctorWeekUsecase>(),
      getIt<WatchConfirmListUsecase>(),
      getIt<WatchPatientAppointmentsUsecase>(),
      getIt<WatchArrivalsUsecase>(),
      getIt<WatchQueueUsecase>(),
      getIt<WatchQueueMovesUsecase>(),
      getIt<ReconcileTicketsUsecase>(),
      getIt<ArriveUsecase>(),
      getIt<AddWalkInUsecase>(),
      getIt<UndoArrivalUsecase>(),
      getIt<CallNextUsecase>(),
      getIt<SetTicketStageUsecase>(),
      getIt<MoveTicketUsecase>(),
      getIt<SetUrgentUsecase>(),
      getIt<WatchDoctorBusyUsecase>(),
      getIt<WatchClashesUsecase>(),
      getIt<WatchDayChoicesUsecase>(),
      getIt<WatchSetupStatusUsecase>(),
      getIt<SetSetupDismissedUsecase>(),
      getIt<SetSetupPageUsecase>(),
      getIt<WatchPracticeCountsUsecase>(),
      getIt<SetClinicKindUsecase>(),
      getIt<AcceptSetupDefaultUsecase>(),
      getIt<FinishSetupUsecase>(),
      getIt<SaveClinicIdentityUsecase>(),
      // slice 010 booking
      getIt<PolicyRepository>(),
      getIt<DeskRepository>(),
      getIt<ConflictsRepository>(),
      // slice 004 use cases
      getIt<WatchPaymentMethodsUsecase>(),
      getIt<WatchPatientBalanceUsecase>(),
      getIt<WatchPatientMoneyUsecase>(),
      getIt<WatchReviewFlagsUsecase>(),
      getIt<ResolveListPriceUsecase>(),
      getIt<RecordVisitAndBillUsecase>(),
      getIt<CollectUsecase>(),
      getIt<TakeDepositUsecase>(),
      getIt<VoidInvoiceUsecase>(),
      getIt<RefundUsecase>(),
      getIt<BuildReceiptUsecase>(),
      getIt<LoadMoneySettingsUsecase>(),
      getIt<LoadClinicCurrencyUsecase>(),
      getIt<LoadBookedItemUsecase>(),
      getIt<LoadDiscountLimitUsecase>(),
      getIt<WatchDiagnosesUsecase>(),
      getIt<DecideReviewFlagUsecase>(),
      getIt<BuildVisitSlipUsecase>(),
      getIt<WatchMoneySettingsUsecase>(),
      getIt<WatchRolesMoneyUsecase>(),
      getIt<SavePaymentMethodUsecase>(),
      getIt<ReorderPaymentMethodsUsecase>(),
      getIt<SaveRoleMoneyUsecase>(),
      // slice 005 use cases
      // slice 006 use cases
      getIt<UploadLogoUsecase>(),
      getIt<LogoCache>(),
      getIt<WatchAllDiagnosesUsecase>(),
      getIt<SaveDiagnosisUsecase>(),
      getIt<WatchPatientDiagnosesUsecase>(),
      getIt<RecordBalanceReminderUsecase>(),
      getIt<WatchTodayScreenUsecase>(),
      getIt<LoadFlowsUsecase>(),
      getIt<WatchGuideMarksUsecase>(),
      getIt<WatchGuideSettingsUsecase>(),
      getIt<WatchHelpUsecase>(),
      getIt<SetHelpUsecase>(),
      getIt<NoteHelpDayUsecase>(),
      getIt<WatchOpenDayUsecase>(),
      getIt<WatchCashDaysUsecase>(),
      getIt<LoadCashDayUsecase>(),
      getIt<BuildClosingReportUsecase>(),
      getIt<WatchCashAccountsUsecase>(),
      getIt<WatchCashSettingsUsecase>(),
      getIt<PreviousClosingUsecase>(),
      getIt<OpenCashDayUsecase>(),
      getIt<CloseCashDayUsecase>(),
      getIt<CloseOtherPcDayUsecase>(),
      getIt<TransferCashUsecase>(),
      getIt<ReverseTransferUsecase>(),
      getIt<SaveCashAccountUsecase>(),
      getIt<WatchRolesUsecase>(),
      getIt<AuditLocal>(),
      getIt<WatchAuditUsecase>(),
      getIt<ListAuditMembersUsecase>(),
      getIt<SaveRoleUsecase>(),
      getIt<CopyRoleUsecase>(),
      getIt<DeleteRoleReassignUsecase>(),
      getIt<SetMemberRoleUsecase>(),
      getIt<WatchPendingApprovalsUsecase>(),
      getIt<WatchApprovalsForEntityUsecase>(),
      getIt<ListApproversUsecase>(),
      getIt<RequestApprovalUsecase>(),
      getIt<ApproveWithPinUsecase>(),
      getIt<DecideApprovalUsecase>(instanceName: 'approve'),
      getIt<DecideApprovalUsecase>(instanceName: 'reject'),
      getIt<CancelApprovalUsecase>(),
      getIt<LicenceWriteGuard>(),
      getIt<LicenceRecheck>(),
      getIt<LicenceRepository>(),
      getIt<TrustedClock>(),
      getIt<RecordServerContact>(),
      getIt<TickTrustedClock>(),
      getIt<WatchLicence>(),
      getIt<LicenceCubit>(),
    ];
    expect(built, everyElement(isNotNull));
  });
}
