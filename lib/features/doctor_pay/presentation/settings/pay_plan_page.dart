import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/single_child_widget.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/doctor_pay/domain/pay_links.dart';
import 'package:synapse/features/doctor_pay/domain/rules/doctor_pay_calculator.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_lookups_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/pay_plan_screen.dart';

/// The `/settings/doctors/:id/pay` page with its cubits (the router opens it). [canEdit]: the
/// owner or `doctors.manage`; others see the plan without Save.
class PayPlanPage extends StatelessWidget {
  const PayPlanPage({required this.doctorId, required this.canEdit, super.key});

  final String doctorId;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final String today = PayDay.of(
      ClinicTime.at(getIt<ClockService>().now(), ClinicTime.clinicZone).date,
    );
    return MultiBlocProvider(
      providers: <SingleChildWidget>[
        BlocProvider<PayPlanCubit>(
          create: (_) => PayPlanCubit(
            doctorId: doctorId,
            today: today,
            branchId: getIt<CurrentIdentity>().branchId,
            canEdit: canEdit,
            watchPlans: getIt(),
            watchRules: getIt(),
            watchLastPayout: getIt(),
            savePlan: getIt(),
            saveRule: getIt(),
            removeRule: getIt(),
            calculator: getIt<DoctorPayCalculator>(),
            previewBackfill: getIt<PreviewBackfillUsecase>(),
            applyBackfill: getIt<ApplyBackfillUsecase>(),
          )..start(),
        ),
        BlocProvider<PayLookupsCubit>(
          create: (_) => PayLookupsCubit(
            doctorId: doctorId,
            languageCode: context.locale.languageCode,
            watchDoctor: getIt(),
            watchServices: getIt(),
            watchDepartments: getIt(),
            watchBranches: getIt(),
            watchClinicMode: getIt<LocalDoctorPayDatasource>().watchClinicLongMode,
            saveClinicMode: getIt<LocalDoctorPayDatasource>().setClinicLongMode,
          )..start(),
        ),
      ],
      child: PayPlanScreen(currency: CurrencyCode.of(getIt<ClinicRulesWatcher>().current.currency)),
    );
  }
}
