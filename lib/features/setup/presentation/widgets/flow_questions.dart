import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_key_editor.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_tree.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/setup/domain/rules/clinic_recipes.dart';

/// "{label} (recommended)" for the answer the clinic kind recommends.
String withRecommended(String label, {required bool recommended}) =>
    recommended ? SetupStrings.wizRecommended.tr(args: <String>[label]) : label;

/// "Who records what the doctor did?" (`work_mode`, the clinic's own value in the policy tree).
class WorkModeQuestion extends StatelessWidget {
  const WorkModeQuestion({required this.recipe, required this.enabled, super.key});

  final ClinicRecipe recipe;
  final bool enabled;

  static const Map<String, String> _options = <String, String>{
    'reception_all': BookingPolicyStrings.bpWorkReception,
    'doctor_records': BookingPolicyStrings.bpWorkDoctor,
  };

  @override
  Widget build(BuildContext context) {
    final BookingPoliciesCubit cubit = context.read<BookingPoliciesCubit>();
    return BlocBuilder<BookingPoliciesCubit, BookingPoliciesState>(
      builder: (BuildContext context, BookingPoliciesState s) {
        PolicyNode? clinic;
        for (final PolicyNode n in s.nodes) {
          if (n.level == PolicyLevel.institution) {
            clinic = n;
          }
        }
        if (clinic == null) {
          return const SizedBox.shrink();
        }
        final PolicyNode node = clinic;
        final bool own = s.overrides(node, PolicyKey.workMode);
        final Object? stored = PolicyKeyEditor.valueOf(s.settingsAt(node), PolicyKey.workMode);
        final String value = own && _options.containsKey(stored)
            ? stored! as String
            : recipe.workMode;
        return AppSegmented<String>(
          key: const ValueKey<String>('setup_work_mode'),
          label: SetupStrings.workWho.tr(),
          help: policyKeyInfoKey(PolicyKey.workMode).tr(),
          description: policyKeyDescKey(PolicyKey.workMode).tr(),
          segments: <AppSegment<String>>[
            for (final MapEntry<String, String> o in _options.entries)
              AppSegment<String>(
                value: o.key,
                label: withRecommended(o.value.tr(), recommended: o.key == recipe.workMode),
              ),
          ],
          value: value,
          onChanged: (String v) {
            if (!enabled || s.busy || (own && v == value)) {
              return;
            }
            cubit.select(node);
            unawaited(cubit.setValue(PolicyKey.workMode, v));
          },
        );
      },
    );
  }
}

/// "When is a visit a follow-up?": the clinic's own follow-up rule (a specialty or a doctor can
/// have its own). The recipe's rule is shown as recommended until the clinic saves one.
class FollowUpQuestion extends StatelessWidget {
  const FollowUpQuestion({required this.recipe, required this.enabled, super.key});

  final ClinicRecipe recipe;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ClinicRulesCubit, ClinicRulesState>(
      builder: (BuildContext context, ClinicRulesState s) {
        final BookingSettings? b = s.rules?.booking;
        if (b == null) {
          return const SizedBox.shrink();
        }
        return _FollowUpForm(
          key: ValueKey<String>('setup_fu_${b.followUpMode}_${b.followUpDays}_${b.followUpFee}'),
          saved: b,
          recipe: recipe.followUp,
          busy: s.busy,
          enabled: enabled,
        );
      },
    );
  }
}

class _FollowUpForm extends StatefulWidget {
  const _FollowUpForm({
    required this.saved,
    required this.recipe,
    required this.busy,
    required this.enabled,
    super.key,
  });

  final BookingSettings saved;
  final RecipeFollowUp recipe;
  final bool busy;
  final bool enabled;

  @override
  State<_FollowUpForm> createState() => _FollowUpFormState();
}

class _FollowUpFormState extends State<_FollowUpForm> {
  /// Nothing saved yet: the recipe's answer is pre-selected and must be saved once.
  late final bool _fresh = widget.saved.followUpMode == null;
  late String _mode = widget.saved.followUpMode ?? widget.recipe.mode.wire;
  late String _fee = _fresh ? (widget.recipe.paid ? 'paid' : 'free') : widget.saved.followUpFee;
  late final TextEditingController _days = TextEditingController(
    text:
        '${_fresh ? (widget.recipe.days ?? widget.saved.followUpDays) : widget.saved.followUpDays}',
  )..addListener(_typed);

  void _typed() => setState(() {});

  @override
  void dispose() {
    _days
      ..removeListener(_typed)
      ..dispose();
    super.dispose();
  }

  int? get _typedDays {
    final int? d = int.tryParse(_days.text.trim());
    return d != null && d >= 1 && d <= 365 ? d : null;
  }

  @override
  Widget build(BuildContext context) {
    final BookingSettings b = widget.saved;
    final RecipeFollowUp r = widget.recipe;
    const String none = 'none';
    final int? days = _mode == none ? b.followUpDays : _typedDays;
    final bool changed =
        _fresh ||
        _mode != b.followUpMode ||
        (_mode != none && (_fee != b.followUpFee || days != b.followUpDays));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppSegmented<String>(
          key: const ValueKey<String>('setup_follow_up_mode'),
          label: SetupStrings.workFollowUp.tr(),
          help: SetupStrings.workFollowUpInfo.tr(),
          description: SetupStrings.descFollowUp.tr(),
          segments: <AppSegment<String>>[
            for (final (String v, String label) in <(String, String)>[
              ('auto', BookingStrings.fuAuto),
              ('doctor_decides', BookingStrings.fuDoctor),
              (none, BookingStrings.fuNone),
            ])
              AppSegment<String>(
                value: v,
                label: withRecommended(label.tr(), recommended: v == r.mode.wire),
              ),
          ],
          value: _mode,
          onChanged: (String v) => setState(() => _mode = v),
        ),
        if (_mode != none) ...<Widget>[
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: AppTextField(
              key: const ValueKey<String>('setup_follow_up_days'),
              controller: _days,
              label: SetupStrings.workFollowUpDays.tr(),
              help: SetupStrings.workFollowUpDaysInfo.tr(),
              description: SetupStrings.descFollowUpDays.tr(),
              kind: AppTextFieldKind.number,
              errorText: days == null ? SetupStrings.workDaysInvalid.tr() : null,
            ),
          ),
          AppSegmented<String>(
            key: const ValueKey<String>('setup_follow_up_fee'),
            label: BookingStrings.fuFee.tr(),
            help: SetupStrings.workFollowUpFeeInfo.tr(),
            description: SetupStrings.descFollowUpFee.tr(),
            segments: <AppSegment<String>>[
              AppSegment<String>(
                value: 'free',
                label: withRecommended(BookingStrings.fuFeeFree.tr(), recommended: !r.paid),
              ),
              AppSegment<String>(
                value: 'paid',
                label: withRecommended(BookingStrings.fuFeePaid.tr(), recommended: r.paid),
              ),
            ],
            value: _fee,
            onChanged: (String v) => setState(() => _fee = v),
          ),
        ],
        if (changed)
          AppButton(
            key: const ValueKey<String>('setup_follow_up_save'),
            label: SetupStrings.workFollowUpSave.tr(),
            variant: AppButtonVariant.soft,
            isLoading: widget.busy,
            onPressed: !widget.enabled || widget.busy || days == null ? null : () => _save(days),
          ),
        if (!widget.enabled)
          Text(
            SetupStrings.needsInternet.tr(),
            style: context.type.caption.copyWith(color: context.colors.warning),
          ),
      ],
    );
  }

  void _save(int days) {
    // The same shape Settings writes: only the follow-up part of the clinic's booking rules.
    final Map<String, dynamic> rule = widget.saved
        .copyWith(followUpMode: () => _mode, followUpFee: _fee, followUpDays: days)
        .toMap();
    unawaited(
      context.read<ClinicRulesCubit>().save(<String, dynamic>{
        'booking': <String, dynamic>{
          'follow_up_days': rule['follow_up_days'],
          'follow_up': rule['follow_up'],
        },
      }),
    );
  }
}
