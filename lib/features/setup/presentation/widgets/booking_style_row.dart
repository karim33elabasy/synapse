import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/setup/domain/rules/clinic_recipes.dart';
import 'package:synapse/features/setup/presentation/widgets/setup_choice_card.dart';

/// The five booking styles: icon and label (a translation key).
const List<(BookingPolicy, IconData, String)> kBookingStyles = <(BookingPolicy, IconData, String)>[
  (BookingPolicy.fixedTime, AppIcons.clock, BookingPolicyStrings.bpPolicyFixed),
  (BookingPolicy.mixed, AppIcons.calendar, BookingPolicyStrings.bpPolicyMixed),
  (BookingPolicy.period, AppIcons.sun, BookingPolicyStrings.bpPolicyPeriod),
  (BookingPolicy.bookingOrder, AppIcons.queue, BookingPolicyStrings.bpPolicyOrder),
  (BookingPolicy.walkIn, AppIcons.patients, BookingPolicyStrings.bpPolicyWalkIn),
];

String styleLabelKey(BookingPolicy p) =>
    kBookingStyles.firstWhere(((BookingPolicy, IconData, String) s) => s.$1 == p).$3;

/// One row of page 6: the whole clinic or one department, its five picture answers, the follow-up
/// the chosen style needs, and its doctors with their own style when they have one.
class BookingStyleRow extends StatelessWidget {
  const BookingStyleRow({
    required this.node,
    required this.title,
    required this.recipe,
    required this.enabled,
    required this.doctors,
    super.key,
  });

  final PolicyNode node;
  final String title;
  final ClinicRecipe recipe;
  final bool enabled;
  final List<PolicyNode> doctors;

  /// Sets [policy] at [n], plus the value the style needs when the node has none yet (the recipe's
  /// slot length or bookings per period).
  static Future<void> choose(
    BuildContext context,
    PolicyNode n,
    BookingPolicy policy,
    ClinicRecipe recipe,
  ) async {
    final BookingPoliciesCubit cubit = context.read<BookingPoliciesCubit>()..select(n);
    await cubit.setValue(PolicyKey.policy, policy.wire);
    final BookingPoliciesState s = cubit.state;
    if (policy == BookingPolicy.fixedTime || policy == BookingPolicy.mixed) {
      if (recipe.slotMinutes != null && !s.overrides(n, PolicyKey.slotMinutes)) {
        cubit.select(n);
        await cubit.setValue(PolicyKey.slotMinutes, recipe.slotMinutes);
      }
    }
    if (policy == BookingPolicy.period || policy == BookingPolicy.bookingOrder) {
      if (recipe.periodMax != null && !s.overrides(n, PolicyKey.periodMax)) {
        cubit.select(n);
        await cubit.setValue(PolicyKey.periodMax, recipe.periodMax);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final BookingPoliciesState s = context.watch<BookingPoliciesCubit>().state;
    final BookingSettings here = s.settingsAt(node);
    final bool own = s.overrides(node, PolicyKey.policy);
    final BookingPolicy recommended = BookingPolicy.fromWire(recipe.policy);
    return Column(
      key: ValueKey<String>('setup_style_${node.key}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(title, style: context.type.subtitle.copyWith(color: c.textPrimary)),
        Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final (BookingPolicy p, IconData icon, String label) in kBookingStyles)
              SetupChoiceCard(
                key: ValueKey<String>('setup_style_${node.key}_${p.wire}'),
                width: 150,
                icon: icon,
                title: label.tr(),
                badge: p == recommended ? SetupStrings.recommendedFor.tr() : null,
                selected: (own || node.level != PolicyLevel.institution) && here.policy == p,
                onPressed: !enabled || s.busy
                    ? null
                    : () => unawaited(choose(context, node, p, recipe)),
              ),
          ],
        ),
        if (here.policy == BookingPolicy.period || here.policy == BookingPolicy.bookingOrder)
          _PeriodMaxField(
            key: ValueKey<String>('setup_pmax_${node.key}_${here.maxPerPeriod}'),
            node: node,
            saved: here.maxPerPeriod,
            recommended: recipe.periodMax,
            enabled: enabled,
          ),
        for (final PolicyNode d in doctors)
          _DoctorLine(doctor: d, recipe: recipe, enabled: enabled),
      ],
    );
  }
}

/// "How many bookings in one period?" for periods and booking numbers (1–200).
class _PeriodMaxField extends StatefulWidget {
  const _PeriodMaxField({
    required this.node,
    required this.saved,
    required this.recommended,
    required this.enabled,
    super.key,
  });

  final PolicyNode node;
  final int? saved;
  final int? recommended;
  final bool enabled;

  @override
  State<_PeriodMaxField> createState() => _PeriodMaxFieldState();
}

class _PeriodMaxFieldState extends State<_PeriodMaxField> {
  late final TextEditingController _c = TextEditingController(
    text: '${widget.saved ?? widget.recommended ?? ''}',
  )..addListener(() => setState(() {}));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  int? get _value {
    final int? v = int.tryParse(_c.text.trim());
    return v != null && v >= 1 && v <= 200 ? v : null;
  }

  @override
  Widget build(BuildContext context) {
    final int? v = _value;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: AppSizes.s12,
      children: <Widget>[
        SizedBox(
          width: 260,
          child: AppTextField(
            controller: _c,
            label: SetupStrings.stylePeriodMax.tr(),
            description: SetupStrings.stylePeriodMaxDesc.tr(),
            kind: AppTextFieldKind.number,
            errorText: v == null ? SetupStrings.stylePeriodMaxInvalid.tr() : null,
          ),
        ),
        if (v != null && v != widget.saved)
          AppButton(
            label: SetupStrings.save.tr(),
            variant: AppButtonVariant.soft,
            onPressed: !widget.enabled
                ? null
                : () {
                    final BookingPoliciesCubit cubit = context.read<BookingPoliciesCubit>()
                      ..select(widget.node);
                    unawaited(cubit.setValue(PolicyKey.periodMax, v));
                  },
          ),
      ],
    );
  }
}

/// A doctor under the department: the style in force, "Own style" when the doctor has one, and
/// "Change" or "Follow the department".
class _DoctorLine extends StatelessWidget {
  const _DoctorLine({required this.doctor, required this.recipe, required this.enabled});

  final PolicyNode doctor;
  final ClinicRecipe recipe;
  final bool enabled;

  Future<void> _change(BuildContext context, BookingPolicy current) async {
    final BookingPolicy? picked = await showAppDialog<BookingPolicy>(
      context,
      builder: (BuildContext dialogContext) => AppDialog(
        title: SetupStrings.styleDoctorTitle.tr(args: <String>[doctor.name]),
        body: Wrap(
          spacing: AppSizes.s8,
          runSpacing: AppSizes.s8,
          children: <Widget>[
            for (final (BookingPolicy p, IconData icon, String label) in kBookingStyles)
              SetupChoiceCard(
                width: 150,
                icon: icon,
                title: label.tr(),
                selected: p == current,
                onPressed: () => Navigator.of(dialogContext).pop(p),
              ),
          ],
        ),
      ),
    );
    if (picked != null && picked != current && context.mounted) {
      await BookingStyleRow.choose(context, doctor, picked, recipe);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final BookingPoliciesState s = context.watch<BookingPoliciesCubit>().state;
    final BookingPolicy p = s.settingsAt(doctor).policy;
    final bool own = s.overrides(doctor, PolicyKey.policy);
    return Row(
      key: ValueKey<String>('setup_style_doctor_${doctor.id}'),
      spacing: AppSizes.s12,
      children: <Widget>[
        Icon(AppIcons.doctors, size: AppSizes.iconDesktop, color: c.textMuted),
        Expanded(
          child: Text(
            own
                ? SetupStrings.styleDoctorOwn.tr(args: <String>[doctor.name, styleLabelKey(p).tr()])
                : SetupStrings.styleDoctorFollows.tr(
                    args: <String>[doctor.name, styleLabelKey(p).tr()],
                  ),
            style: context.type.body.copyWith(color: c.textPrimary),
          ),
        ),
        if (own)
          AppButton(
            label: SetupStrings.styleFollowDepartment.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: !enabled || s.busy
                ? null
                : () {
                    final BookingPoliciesCubit cubit = context.read<BookingPoliciesCubit>()
                      ..select(doctor);
                    unawaited(cubit.follow(PolicyKey.policy));
                  },
          ),
        AppButton(
          label: SetupStrings.styleChange.tr(),
          variant: AppButtonVariant.secondary,
          onPressed: !enabled || s.busy ? null : () => unawaited(_change(context, p)),
        ),
      ],
    );
  }
}
