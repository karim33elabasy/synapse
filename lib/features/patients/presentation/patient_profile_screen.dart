import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/patients_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/billing/presentation/widgets/patient_diagnoses_section.dart';
import 'package:synapse/features/billing/presentation/widgets/patient_money_section.dart';
import 'package:synapse/features/booking/presentation/widgets/patient_appointments_section.dart';
import 'package:synapse/features/patients/domain/entities/patient_entity.dart';
import 'package:synapse/features/patients/domain/entities/patient_summary_entity.dart';
import 'package:synapse/features/patients/presentation/manager/watch_patient_cubits.dart';
import 'package:synapse/features/patients/presentation/patients_factory.dart';
import 'package:synapse/features/patients/presentation/widgets/edit_patient_sheet.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_details_section.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_header.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_side_sections.dart';

/// A patient's file: who they are, their details, family and history. One primary
/// action: Edit.
class PatientProfileScreen extends StatefulWidget {
  const PatientProfileScreen({required this.patientId, super.key});

  final String patientId;

  @override
  State<PatientProfileScreen> createState() => _PatientProfileScreenState();
}

class _PatientProfileScreenState extends State<PatientProfileScreen> {
  @override
  void initState() {
    super.initState();
    _watch();
  }

  @override
  void didUpdateWidget(PatientProfileScreen old) {
    super.didUpdateWidget(old);
    if (old.patientId != widget.patientId) {
      _watch();
    }
  }

  void _watch() {
    context.read<WatchPatientCubit>().watch(widget.patientId);
    context.read<WatchFamilyCubit>().watch(widget.patientId);
    context.read<WatchHistoryCubit>().watch(widget.patientId);
  }

  Future<void> _edit(PatientEntity patient) async {
    final GoRouter router = GoRouter.of(context);
    final EditSheetResult? result = await showEditPatientSheet(
      context,
      factory: context.read<PatientsFactory>(),
      clock: context.read<ClockService>(),
      patient: patient,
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
        final bool wide = MediaQuery.sizeOf(context).width >= AppSizes.bpDesktop;
        final Widget details = PatientDetailsSection(patient: p);
        final Widget side = Column(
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
            PatientDiagnosesSection(contactId: p.id),
            PatientMoneySection(contactId: p.id),
            const PatientFamilySection(),
            const SizedBox(height: AppSizes.s16),
            const PatientHistorySection(),
          ],
        );
        return CallbackShortcuts(
          bindings: <ShortcutActivator, VoidCallback>{
            const SingleActivator(LogicalKeyboardKey.escape): () => context.go(AppRoutes.patients),
          },
          child: SingleChildScrollView(
            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                PatientHeader(patient: p, onEdit: () => _edit(p)),
                const SizedBox(height: AppSizes.s16),
                if (wide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(flex: 3, child: details),
                      const SizedBox(width: AppSizes.s16),
                      Expanded(flex: 2, child: side),
                    ],
                  )
                else ...<Widget>[details, const SizedBox(height: AppSizes.s16), side],
              ],
            ),
          ),
        );
      },
    );
  }
}
