import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/setup/domain/rules/clinic_recipes.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';
import 'package:synapse/features/setup/presentation/widgets/booking_style_row.dart';
import 'package:synapse/features/setup/presentation/widgets/flow_questions.dart';

/// Page 6: "How does each doctor take patients?". Five picture answers for the whole clinic and per
/// department, a doctor's own style, the one follow-up each style needs, then who records the visit
/// and the follow-up rule. Everything is the same data as Settings › Booking policies.
class BookingStylePage extends StatelessWidget {
  const BookingStylePage({required this.status, required this.access, super.key});

  final SetupStatus status;
  final SetupAccess access;

  @override
  Widget build(BuildContext context) {
    final ClinicRecipe recipe = ClinicRecipe.of(status.kind);
    final bool policies = context.read<BookingPoliciesCubit?>() != null;
    final bool rules = access.clinic && context.read<ClinicRulesCubit?>() != null;
    if (!policies) {
      return Text(
        SetupStrings.styleNoAccess.tr(),
        style: context.type.body.copyWith(color: context.colors.textSecondary),
      );
    }
    return OnlineScope(
      builder: (BuildContext context, bool online) =>
          BlocBuilder<BookingPoliciesCubit, BookingPoliciesState>(
            builder: (BuildContext context, BookingPoliciesState s) {
              if (s.loading) {
                return const AppSkeleton(rows: 4);
              }
              final List<PolicyNode> clinic = s.nodes
                  .where((PolicyNode n) => n.level == PolicyLevel.institution)
                  .toList();
              final List<PolicyNode> departments = s.nodes
                  .where((PolicyNode n) => n.level == PolicyLevel.department)
                  .toList();
              final List<PolicyNode> doctors = s.nodes
                  .where((PolicyNode n) => n.level == PolicyLevel.doctor)
                  .toList();
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSizes.s20,
                children: <Widget>[
                  if (!online)
                    Text(
                      SettingsStrings.needsInternetHint.tr(),
                      style: context.type.body.copyWith(color: context.colors.warning),
                    ),
                  for (final PolicyNode n in clinic)
                    BookingStyleRow(
                      node: n,
                      title: SetupStrings.styleWholeClinic.tr(),
                      recipe: recipe,
                      enabled: online,
                      doctors: doctors.where((PolicyNode d) => d.departmentId == null).toList(),
                    ),
                  for (final PolicyNode n in departments)
                    BookingStyleRow(
                      node: n,
                      title: n.name,
                      recipe: recipe,
                      enabled: online,
                      doctors: doctors.where((PolicyNode d) => d.departmentId == n.id).toList(),
                    ),
                  if (s.failure != null)
                    Text(
                      s.failure!.messageKey.tr(),
                      style: context.type.caption.copyWith(color: context.colors.danger),
                    ),
                  WorkModeQuestion(recipe: recipe, enabled: online),
                  if (rules) FollowUpQuestion(recipe: recipe, enabled: online),
                ],
              );
            },
          ),
    );
  }
}
