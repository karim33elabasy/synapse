import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_lookups_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/pay_plan_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/advanced_section.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/history_section.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/preset_section.dart';
import 'package:synapse/features/doctor_pay/presentation/settings/preview_section.dart';

/// Settings › Doctors › Pay (`/settings/doctors/:id/pay`, specs/015 T020): choose a way of paying,
/// type its numbers, check the preview, open Advanced when needed, pick the start date and save a
/// dated version. Needs a [PayPlanCubit] and a [PayLookupsCubit] above it.
class PayPlanScreen extends StatelessWidget {
  const PayPlanScreen({required this.currency, super.key});

  final CurrencyCode currency;

  @override
  Widget build(BuildContext context) {
    final PayPlanCubit cubit = context.read<PayPlanCubit>();
    return BlocConsumer<PayPlanCubit, PayPlanState>(
      listenWhen: (PayPlanState a, PayPlanState b) => a.savedAt != b.savedAt,
      listener: (BuildContext context, PayPlanState s) =>
          AppToast.show(context, message: DoctorPayStrings.planSaved.tr(), tone: AppTone.success),
      builder: (BuildContext context, PayPlanState s) {
        final PayLookups lookups = context.watch<PayLookupsCubit>().state;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              overline: lookups.doctorName.isEmpty ? null : DoctorPayStrings.planTitle.tr(),
              title: lookups.doctorName.isEmpty
                  ? DoctorPayStrings.planTitle.tr()
                  : lookups.doctorName,
              help: DoctorPayStrings.planHelp.tr(),
              leading: AppIconButton(
                icon: AppIcons.chevronStart(context),
                tooltip: DoctorPayStrings.planBack.tr(),
                onPressed: () => context.go(AppRoutes.doctorOf(cubit.doctorId)),
              ),
              primaryAction: _SaveButton(cubit: cubit, state: s),
            ),
            Expanded(
              child: !s.loaded
                  ? const AppSkeleton(rows: 4)
                  : SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSizes.s24,
                        children: <Widget>[
                          if (s.failure != null)
                            Text(
                              s.failure!.messageKey.tr(),
                              key: const ValueKey<String>('plan_failure'),
                              style: context.type.body.copyWith(color: context.colors.danger),
                            ),
                          PresetSection(state: s, cubit: cubit, currency: currency),
                          if (s.chosen)
                            PreviewSection(
                              state: s,
                              cubit: cubit,
                              currency: currency,
                              doctorName: lookups.doctorName,
                            ),
                          AdvancedSection(
                            state: s,
                            cubit: cubit,
                            lookups: lookups,
                            currency: currency,
                          ),
                          HistorySection(state: s, cubit: cubit, currency: currency),
                          const SizedBox(height: AppSizes.s8),
                        ],
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.cubit, required this.state});

  final PayPlanCubit cubit;
  final PayPlanState state;

  String? _why() => switch (cubit.problem) {
    null => null,
    PlanProblem.loading => DoctorPayStrings.whyLoading.tr(),
    PlanProblem.noRight => DoctorPayStrings.whyNoRight.tr(),
    PlanProblem.noPreset => DoctorPayStrings.whyNoPreset.tr(),
    PlanProblem.field => DoctorPayStrings.whyField.tr(),
    PlanProblem.periodPaid => DoctorPayStrings.errPlanPeriodPaid.tr(),
  };

  @override
  Widget build(BuildContext context) {
    final String? why = _why();
    return AppButton(
      key: const ValueKey<String>('plan_save'),
      label: DoctorPayStrings.planSave.tr(),
      isLoading: state.saving,
      disabledReason: why,
      onPressed: why != null || state.saving ? null : () => unawaited(cubit.save()),
    );
  }
}
