import 'package:dartz/dartz.dart' show Either, Unit;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/doctors_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/phone_util.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_tabs.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/catalog/domain/entities/department_entity.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/doctor_absence_section.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/params/doctor_params.dart';
import 'package:synapse/features/doctors/presentation/doctor_actions.dart';
import 'package:synapse/features/doctors/presentation/doctor_sheet.dart';
import 'package:synapse/features/doctors/presentation/manager/doctor_cubits.dart';
import 'package:synapse/features/doctors/presentation/widgets/doctor_follow_up_dialog.dart';
import 'package:synapse/features/doctors/presentation/widgets/doctor_services_tab.dart';
import 'package:synapse/features/doctors/presentation/widgets/working_hours_tab.dart';

enum _ProfileTab { details, services, hours }

/// One doctor (specs/003 T093): header, then Details · Services and prices · Working hours.
class DoctorProfileScreen extends StatefulWidget {
  const DoctorProfileScreen({
    required this.doctorId,
    required this.actions,
    this.openHours = false,
    this.branchId,
    super.key,
  });

  final String doctorId;
  final DoctorActions actions;

  /// Opens on Working hours ("Weekly schedule" from the Today view).
  final bool openHours;

  /// This PC's branch (the absence form's "this branch"); null hides the absence section.
  final String? branchId;

  @override
  State<DoctorProfileScreen> createState() => _DoctorProfileScreenState();
}

class _DoctorProfileScreenState extends State<DoctorProfileScreen> {
  late _ProfileTab _tab = widget.openHours ? _ProfileTab.hours : _ProfileTab.details;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DoctorProfileCubit, StreamState<DoctorProfileData>>(
      builder: (BuildContext context, StreamState<DoctorProfileData> state) {
        if (state is FailureStreamState<DoctorProfileData>) {
          return AppEmptyState(icon: AppIcons.doctors, title: state.failure.messageKey.tr());
        }
        if (state is! SuccessStreamState<DoctorProfileData>) {
          return const Center(child: CircularProgressIndicator());
        }
        final DoctorEntity? doctor = state.data.doctor;
        if (doctor == null) {
          return AppEmptyState(icon: AppIcons.doctors, title: DoctorsStrings.emptyTitle.tr());
        }
        return _body(context, doctor, state.data);
      },
    );
  }

  Widget _body(BuildContext context, DoctorEntity doctor, DoctorProfileData data) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        AppPageHeader(
          title: doctor.displayName,
          subtitle: doctor.departmentName ?? AppFormat.emptyValue,
          leading: AppIconButton(
            icon: AppIcons.chevronStart(context),
            tooltip: DoctorsStrings.title.tr(),
            onPressed: () => context.go(AppRoutes.doctors),
          ),
          primaryAction: widget.actions.canManageDoctors
              ? AppButton(
                  label: DoctorsStrings.profileEdit.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: () => _edit(context, doctor),
                )
              : null,
        ),
        AppTabs<_ProfileTab>(
          tabs: <AppTab<_ProfileTab>>[
            AppTab<_ProfileTab>(
              value: _ProfileTab.details,
              label: DoctorsStrings.profileTabDetails.tr(),
            ),
            AppTab<_ProfileTab>(
              value: _ProfileTab.services,
              label: DoctorsStrings.profileTabServices.tr(),
            ),
            AppTab<_ProfileTab>(
              value: _ProfileTab.hours,
              label: DoctorsStrings.profileTabHours.tr(),
            ),
          ],
          value: _tab,
          onChanged: (_ProfileTab v) => setState(() => _tab = v),
        ),
        const SizedBox(height: AppSizes.s16),
        Expanded(
          child: SingleChildScrollView(
            child: switch (_tab) {
              _ProfileTab.details => _details(context, doctor),
              _ProfileTab.services => DoctorServicesTab(
                doctor: doctor,
                data: data,
                actions: widget.actions,
              ),
              _ProfileTab.hours => WorkingHoursTab(doctor: doctor, actions: widget.actions),
            },
          ),
        ),
      ],
    );
  }

  Widget _details(BuildContext context, DoctorEntity doctor) {
    final AppTypography t = context.type;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _InfoRow(
          label: DoctorsStrings.detailsPhone.tr(),
          value: doctor.phone == null ? AppFormat.emptyValue : PhoneUtil.display(doctor.phone!),
        ),
        _InfoRow(
          label: DoctorsStrings.detailsBranches.tr(),
          value: doctor.branchIds == null
              ? DoctorsStrings.allBranches.tr()
              : DoctorsStrings.detailsBranchesSome.tr(),
        ),
        _InfoRow(
          label: DoctorsStrings.detailsNotes.tr(),
          value: doctor.notes ?? AppFormat.emptyValue,
        ),
        _InfoRow(
          label: BookingStrings.fuSpecialtyButton.tr(),
          value: doctorFollowUpSummary(doctor),
        ),
        if (widget.actions.canManageDoctors && widget.actions.setFollowUpUsecase != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('doctor_follow_up'),
              label: BookingStrings.fuDoctorButton.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () =>
                  showDoctorFollowUpDialog(context, doctor: doctor, actions: widget.actions),
            ),
          ),
        // How the doctor is paid (specs/015 T023).
        if (widget.actions.canManageDoctors)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('doctor_pay'),
              label: DoctorPayStrings.tabPlan.tr(),
              icon: AppIcons.wallet,
              variant: AppButtonVariant.ghost,
              onPressed: () => context.go(AppRoutes.doctorPayOf(doctor.id)),
            ),
          ),
        if (widget.actions.dayActions?.absence != null && widget.branchId != null) ...<Widget>[
          const SizedBox(height: AppSizes.s16),
          DoctorAbsenceSection(
            actions: widget.actions.dayActions!.absence!,
            doctor: doctor,
            branchId: widget.branchId!,
          ),
        ],
        const SizedBox(height: AppSizes.s24),
        if (widget.actions.canManageDoctors)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              label: doctor.isActive
                  ? DoctorsStrings.profileTurnOff.tr()
                  : DoctorsStrings.profileTurnOn.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () => _toggleActive(context, doctor),
            ),
          ),
        if (!doctor.isActive)
          Padding(
            padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
            child: Text(DoctorsStrings.stateInactive.tr(), style: t.caption),
          ),
      ],
    );
  }

  Future<void> _toggleActive(BuildContext context, DoctorEntity doctor) async {
    if (doctor.isActive) {
      final bool? sure = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AppDialog(
          title: DoctorsStrings.profileTurnOffTitle.tr(),
          body: Text(DoctorsStrings.profileTurnOffBody.tr()),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            AppButton(
              label: DoctorsStrings.profileTurnOff.tr(),
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        ),
      );
      if (sure != true || !context.mounted) {
        return;
      }
    }
    final Either<Failure, Unit> result = await widget.actions.setActiveUsecase(
      params: SetDoctorActiveParams(
        id: doctor.id,
        active: !doctor.isActive,
        member: widget.actions.member,
      ),
    );
    if (context.mounted) {
      result.fold(
        (Failure f) => AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger),
        (_) {},
      );
    }
  }

  Future<void> _edit(BuildContext context, DoctorEntity doctor) async {
    final StreamState<List<DepartmentEntity>> deps = context.read<DepartmentsCubit>().state;
    final List<DepartmentEntity> departments = deps is SuccessStreamState<List<DepartmentEntity>>
        ? deps.data
        : const <DepartmentEntity>[];
    final String? id = await showDoctorSheet(
      context,
      departments: departments,
      actions: widget.actions,
      departmentsLive: context
          .read<DepartmentsCubit>()
          .stream
          .map(
            (StreamState<List<DepartmentEntity>> s) =>
                s is SuccessStreamState<List<DepartmentEntity>> ? s.data : null,
          )
          .where((List<DepartmentEntity>? l) => l != null)
          .cast<List<DepartmentEntity>>(),
      doctor: doctor,
    );
    if (id != null && context.mounted) {
      AppToast.show(context, message: DoctorsStrings.saved.tr(), tone: AppTone.success);
    }
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final AppTypography t = context.type;
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: AppSizes.s16 * 8,
            child: Text(label, style: t.label),
          ),
          Expanded(child: Text(value, style: t.body)),
        ],
      ),
    );
  }
}
