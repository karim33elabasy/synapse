import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/region/booking_policy.dart';
import 'package:synapse/core/region/booking_settings.dart';
import 'package:synapse/core/region/when_closed.dart';
import 'package:synapse/core/strings/booking_policy_strings.dart';
import 'package:synapse/core/strings/booking_strings.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/settings/presentation/booking_policies/manager/booking_policies_cubit.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_key_editor.dart';
import 'package:synapse/features/settings/presentation/booking_policies/widgets/policy_tree.dart';
import 'package:synapse/features/settings/presentation/manager/clinic_rules_cubit.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';
import 'package:synapse/features/settings/presentation/widgets/when_closed_section.dart';
import 'package:synapse/features/setup/domain/setup_status.dart';

/// "How does your clinic work?": a few everyday choices, each with its recommended answer already
/// chosen. A change is saved at once through the same cubits the settings screens use.
class SetupWorkPage extends StatelessWidget {
  const SetupWorkPage({required this.access, super.key});

  final SetupAccess access;

  @override
  Widget build(BuildContext context) {
    final bool policies = access.booking && context.read<BookingPoliciesCubit?>() != null;
    final bool money = access.clinic && context.read<MoneySettingsCubit?>() != null;
    final bool rules = access.clinic && context.read<ClinicRulesCubit?>() != null;
    return OnlineScope(
      builder: (BuildContext context, bool online) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s20,
        children: <Widget>[
          if (!online)
            Text(
              SettingsStrings.needsInternetHint.tr(),
              style: context.type.body.copyWith(color: context.colors.warning),
            ),
          if (policies)
            _PolicyChoice(
              policyKey: PolicyKey.workMode,
              question: SetupStrings.workWho,
              options: const <String, String>{
                'reception_all': BookingPolicyStrings.bpWorkReception,
                'doctor_records': BookingPolicyStrings.bpWorkDoctor,
              },
              enabled: online,
            ),
          if (money) _FeeChoice(enabled: online),
          if (policies)
            _PolicyChoice(
              policyKey: PolicyKey.policy,
              question: SetupStrings.workBooking,
              options: const <String, String>{
                'fixed_time': BookingPolicyStrings.bpPolicyFixed,
                'mixed': BookingPolicyStrings.bpPolicyMixed,
                'period': BookingPolicyStrings.bpPolicyPeriod,
                'booking_order': BookingPolicyStrings.bpPolicyOrder,
                'walk_in': BookingPolicyStrings.bpPolicyWalkIn,
              },
              asList: true,
              enabled: online,
            ),
          if (rules)
            BlocBuilder<ClinicRulesCubit, ClinicRulesState>(
              builder: (BuildContext context, ClinicRulesState s) {
                final BookingSettings? b = s.rules?.booking;
                if (b == null) {
                  return const SizedBox.shrink();
                }
                return _FollowUpChoice(
                  // Keyed by the saved rule, so the fields follow a save.
                  key: ValueKey<String>(
                    'setup_fu_${b.followUpMode}_${b.followUpDays}_${b.followUpFee}',
                  ),
                  saved: b,
                  busy: s.busy,
                  enabled: online,
                );
              },
            ),
          if (rules)
            BlocBuilder<ClinicRulesCubit, ClinicRulesState>(
              builder: (BuildContext context, ClinicRulesState s) {
                final WhenClosed? saved = s.rules?.whenClosed;
                if (saved == null) {
                  return const SizedBox.shrink();
                }
                // Saved at once, like the booking choices above.
                return WhenClosedField(
                  key: const ValueKey<String>('setup_when_closed'),
                  value: saved,
                  labelOf: (WhenClosed w) => _withRecommended(
                    whenClosedLabelKey(w).tr(),
                    recommended: w == WhenClosed.recommended,
                  ),
                  onChanged: (WhenClosed w) {
                    if (!online || s.busy || w == saved) {
                      return;
                    }
                    unawaited(
                      context.read<ClinicRulesCubit>().save(<String, dynamic>{
                        'when_closed': w.value,
                      }),
                    );
                  },
                );
              },
            ),
        ],
      ),
    );
  }
}

/// "{label} (recommended)" for the answer a new clinic starts with.
String _withRecommended(String label, {required bool recommended}) =>
    recommended ? SetupStrings.wizRecommended.tr(args: <String>[label]) : label;

/// One booking policy asked as a question, set for the whole clinic (the top of the policy tree).
class _PolicyChoice extends StatelessWidget {
  const _PolicyChoice({
    required this.policyKey,
    required this.question,
    required this.options,
    required this.enabled,
    this.asList = false,
  });

  final PolicyKey policyKey;
  final String question;

  /// Stored value to its label (a translation key).
  final Map<String, String> options;
  final bool enabled;

  /// Many long answers: a list to pick from instead of buttons side by side.
  final bool asList;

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
        // A member limited to some branches cannot set the clinic's own value.
        if (clinic == null) {
          return const SizedBox.shrink();
        }
        final PolicyNode node = clinic;
        final Object? stored = PolicyKeyEditor.valueOf(s.settingsAt(node), policyKey);
        final String value = options.containsKey(stored) ? stored! as String : options.keys.first;
        final String recommended = policyKey.defaultValue! as String;
        String label(String v) => _withRecommended(options[v]!.tr(), recommended: v == recommended);
        void set(String v) {
          if (!enabled || s.busy || v == value) {
            return;
          }
          cubit.select(node);
          unawaited(cubit.setValue(policyKey, v));
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s4,
          children: <Widget>[
            if (asList)
              AppSelect<String>(
                key: ValueKey<String>('setup_${policyKey.wire}'),
                label: question.tr(),
                help: policyKeyInfoKey(policyKey).tr(),
                description: policyKeyDescKey(policyKey).tr(),
                placeholder: question.tr(),
                items: options.keys.toList(),
                labelOf: label,
                value: value,
                onChanged: set,
              )
            else
              AppSegmented<String>(
                key: ValueKey<String>('setup_${policyKey.wire}'),
                label: question.tr(),
                help: policyKeyInfoKey(policyKey).tr(),
                description: policyKeyDescKey(policyKey).tr(),
                segments: <AppSegment<String>>[
                  for (final String v in options.keys)
                    AppSegment<String>(value: v, label: label(v)),
                ],
                value: value,
                onChanged: set,
              ),
            if (s.failure != null)
              Text(
                s.failure!.messageKey.tr(),
                style: context.type.caption.copyWith(color: context.colors.danger),
              ),
          ],
        );
      },
    );
  }
}

/// "When does the patient owe the visit fee?" (`money.fee_due`).
class _FeeChoice extends StatefulWidget {
  const _FeeChoice({required this.enabled});

  final bool enabled;

  @override
  State<_FeeChoice> createState() => _FeeChoiceState();
}

class _FeeChoiceState extends State<_FeeChoice> {
  StreamSubscription<MoneySettingsState>? _sub;

  /// The saved money settings have arrived. Before that a save would write the starting values
  /// over the clinic's own.
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    // Already loaded when another page of the guide opened the same settings first.
    _loaded = cubit.state != const MoneySettingsState();
    _sub = cubit.stream.listen((_) {
      if (mounted && !_loaded) {
        setState(() => _loaded = true);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    return BlocBuilder<MoneySettingsCubit, MoneySettingsState>(
      builder: (BuildContext context, MoneySettingsState s) {
        final bool onArrival = s.money.feeDueOnArrival;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s4,
          children: <Widget>[
            AppSegmented<bool>(
              key: const ValueKey<String>('setup_fee_due'),
              label: SetupStrings.workFee.tr(),
              help: MoneySettingsStrings.infoFeeDue.tr(),
              description: MoneySettingsStrings.descFeeDue.tr(),
              segments: <AppSegment<bool>>[
                AppSegment<bool>(
                  value: false,
                  label: _withRecommended(MoneySettingsStrings.feeOnVisit.tr(), recommended: true),
                ),
                AppSegment<bool>(value: true, label: MoneySettingsStrings.feeOnArrival.tr()),
              ],
              value: onArrival,
              onChanged: (bool v) {
                if (widget.enabled && _loaded && !s.busy && v != onArrival) {
                  unawaited(cubit.saveMoney(s.money.copyWith(feeDueOnArrival: v)));
                }
              },
            ),
            if (s.failure != null)
              Text(
                s.failure!.messageKey.tr(),
                style: context.type.caption.copyWith(color: context.colors.danger),
              ),
          ],
        );
      },
    );
  }
}

/// "How do follow-up visits work?": the clinic's own follow-up rule (a specialty can have its own).
class _FollowUpChoice extends StatefulWidget {
  const _FollowUpChoice({
    required this.saved,
    required this.busy,
    required this.enabled,
    super.key,
  });

  final BookingSettings saved;
  final bool busy;
  final bool enabled;

  @override
  State<_FollowUpChoice> createState() => _FollowUpChoiceState();
}

class _FollowUpChoiceState extends State<_FollowUpChoice> {
  static const String _auto = 'auto';
  static const String _none = 'none';

  late String _mode = widget.saved.followUpMode ?? _auto;
  late String _fee = widget.saved.followUpFee;
  late final TextEditingController _days = TextEditingController(
    text: '${widget.saved.followUpDays}',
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
    final int? days = _mode == _none ? b.followUpDays : _typedDays;
    final bool changed =
        _mode != (b.followUpMode ?? _auto) ||
        (_mode != _none && (_fee != b.followUpFee || days != b.followUpDays));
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
            AppSegment<String>(
              value: _auto,
              label: _withRecommended(BookingStrings.fuAuto.tr(), recommended: true),
            ),
            AppSegment<String>(value: 'doctor_decides', label: BookingStrings.fuDoctor.tr()),
            AppSegment<String>(value: _none, label: BookingStrings.fuNone.tr()),
          ],
          value: _mode,
          onChanged: (String v) => setState(() => _mode = v),
        ),
        if (_mode != _none) ...<Widget>[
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
                label: _withRecommended(BookingStrings.fuFeeFree.tr(), recommended: true),
              ),
              AppSegment<String>(value: 'paid', label: BookingStrings.fuFeePaid.tr()),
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
