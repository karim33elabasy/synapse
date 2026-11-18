import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/approvals/domain/entities/approval_policy.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/policy_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/settings/presentation/manager/approval_policy_cubit.dart';
import 'package:synapse/features/settings/presentation/widgets/online_scope.dart';

/// Settings → Approvals and limits policy (`settings.clinic`). One draft, one Save button.
class ApprovalPolicyScreen extends StatelessWidget {
  const ApprovalPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ApprovalPolicyCubit, ApprovalPolicyState>(
      listenWhen: (ApprovalPolicyState a, ApprovalPolicyState b) => a.saved != b.saved,
      listener: (BuildContext context, ApprovalPolicyState s) =>
          AppToast.show(context, message: PolicyStrings.policySaved.tr()),
      builder: (BuildContext context, ApprovalPolicyState s) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('back_to_settings'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: () => context.go(AppRoutes.settings),
              ),
              title: PolicyStrings.policyTitle.tr(),
            ),
            Expanded(
              child: OnlineScope(
                builder: (BuildContext context, bool online) => _PolicyForm(
                  key: ValueKey<String>('policy_${s.policy.toJson()}'),
                  s: s,
                  online: online,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _PolicyForm extends StatefulWidget {
  const _PolicyForm({required this.s, required this.online, super.key});

  final ApprovalPolicyState s;
  final bool online;

  @override
  State<_PolicyForm> createState() => _PolicyFormState();
}

class _PolicyFormState extends State<_PolicyForm> {
  late ApprovalPolicy _p = widget.s.policy;
  late final TextEditingController _hours = TextEditingController(
    text: '${widget.s.policy.expiryHours ?? 4}',
  );

  @override
  void dispose() {
    _hours.dispose();
    super.dispose();
  }

  void _set(ApprovalPolicy p) => setState(() => _p = p);

  void _toggleDay(int d) {
    final List<int> days = <int>[..._p.weeklyOffDays];
    days.contains(d) ? days.remove(d) : days.add(d);
    days.sort();
    _set(_p.copyWith(weeklyOffDays: days));
  }

  @override
  Widget build(BuildContext context) {
    final ApprovalPolicyCubit cubit = context.read<ApprovalPolicyCubit>();
    final bool can = widget.online && !widget.s.busy;
    return SingleChildScrollView(
      padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s16,
        children: <Widget>[
          if (widget.s.failure != null)
            Text(
              widget.s.failure!.messageKey.tr(),
              style: context.type.body.copyWith(color: context.colors.danger),
            ),
          AppSection(
            title: PolicyStrings.policyExpiry.tr(),
            help: PolicyStrings.infoExpiry.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s12,
              children: <Widget>[
                Text(PolicyStrings.policyExpiryHint.tr(), style: context.type.body),
                AppSegmented<ExpiryMode>(
                  segments: <AppSegment<ExpiryMode>>[
                    AppSegment<ExpiryMode>(
                      value: ExpiryMode.dayChange,
                      label: PolicyStrings.policyExpiryDayChange.tr(),
                    ),
                    AppSegment<ExpiryMode>(
                      value: ExpiryMode.afterHours,
                      label: PolicyStrings.policyExpiryAfterHours.tr(args: <String>['…']),
                    ),
                  ],
                  value: _p.expiry,
                  onChanged: (ExpiryMode v) => _set(_p.copyWith(expiry: v)),
                ),
                if (_p.expiry == ExpiryMode.afterHours)
                  AppTextField(
                    key: const ValueKey<String>('policy_hours'),
                    controller: _hours,
                    label: PolicyStrings.policyExpiryHours.tr(),
                    help: PolicyStrings.infoExpiryHours.tr(),
                    kind: AppTextFieldKind.number,
                    onChanged: (String v) => _set(_p.copyWith(expiryHours: () => int.tryParse(v))),
                  ),
              ],
            ),
          ),
          AppSection(
            title: PolicyStrings.policyMode.tr(),
            help: PolicyStrings.infoMode.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s12,
              children: <Widget>[
                Text(PolicyStrings.policyModeHint.tr(), style: context.type.body),
                AppSegmented<ApprovalMode>(
                  segments: <AppSegment<ApprovalMode>>[
                    AppSegment<ApprovalMode>(
                      value: ApprovalMode.both,
                      label: PolicyStrings.policyModeBoth.tr(),
                    ),
                    AppSegment<ApprovalMode>(
                      value: ApprovalMode.pinOnly,
                      label: PolicyStrings.policyModePinOnly.tr(),
                    ),
                    AppSegment<ApprovalMode>(
                      value: ApprovalMode.remoteOnly,
                      label: PolicyStrings.policyModeRemoteOnly.tr(),
                    ),
                  ],
                  value: _p.mode,
                  onChanged: (ApprovalMode v) => _set(_p.copyWith(mode: v)),
                ),
              ],
            ),
          ),
          AppSection(
            title: PolicyStrings.policyDiscountMode.tr(),
            help: PolicyStrings.infoDiscountMode.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s12,
              children: <Widget>[
                Text(PolicyStrings.policyDiscountModeHint.tr(), style: context.type.body),
                AppSegmented<DiscountLimitMode>(
                  segments: <AppSegment<DiscountLimitMode>>[
                    AppSegment<DiscountLimitMode>(
                      value: DiscountLimitMode.percent,
                      label: PolicyStrings.policyDiscountPercent.tr(),
                    ),
                    AppSegment<DiscountLimitMode>(
                      value: DiscountLimitMode.amount,
                      label: PolicyStrings.policyDiscountAmount.tr(),
                    ),
                  ],
                  value: _p.discountLimitMode == DiscountLimitMode.both
                      ? DiscountLimitMode.amount
                      : _p.discountLimitMode,
                  onChanged: (DiscountLimitMode v) => _set(_p.copyWith(discountLimitMode: v)),
                ),
                if (_p.discountLimitMode != DiscountLimitMode.percent)
                  Text(
                    PolicyStrings.policyAmountStepTitle.tr(),
                    style: context.type.body.copyWith(color: context.colors.warning),
                  ),
              ],
            ),
          ),
          AppSection(
            title: PolicyStrings.policyDaysBackMode.tr(),
            help: PolicyStrings.infoDaysBack.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s12,
              children: <Widget>[
                Text(PolicyStrings.policyDaysBackHint.tr(), style: context.type.body),
                AppSegmented<DaysBackMode>(
                  segments: <AppSegment<DaysBackMode>>[
                    AppSegment<DaysBackMode>(
                      value: DaysBackMode.working,
                      label: PolicyStrings.policyDaysWorking.tr(),
                    ),
                    AppSegment<DaysBackMode>(
                      value: DaysBackMode.calendar,
                      label: PolicyStrings.policyDaysCalendar.tr(),
                    ),
                  ],
                  value: _p.daysBackMode,
                  onChanged: (DaysBackMode v) => _set(_p.copyWith(daysBackMode: v)),
                ),
                AppInfoLabel(
                  label: PolicyStrings.policyWeeklyOff.tr(),
                  help: PolicyStrings.infoWeeklyOff.tr(),
                  style: context.type.label,
                ),
                Text(PolicyStrings.policyWeeklyOffHint.tr(), style: context.type.body),
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s8,
                  children: <Widget>[
                    for (int d = 1; d <= 7; d++)
                      AppChip(
                        key: ValueKey<String>('off_day_$d'),
                        label: 'time.weekday.$d'.tr(),
                        selected: _p.weeklyOffDays.contains(d),
                        onPressed: () => _toggleDay(d),
                      ),
                  ],
                ),
                Wrap(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    AppButton(
                      key: const ValueKey<String>('preset_egypt'),
                      label: PolicyStrings.policyPresetEgypt.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _set(_p.copyWith(weeklyOffDays: <int>[5])),
                    ),
                    AppButton(
                      key: const ValueKey<String>('preset_gulf'),
                      label: PolicyStrings.policyPresetGulf.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => _set(_p.copyWith(weeklyOffDays: <int>[5, 6])),
                    ),
                  ],
                ),
              ],
            ),
          ),
          AppSection(
            title: PolicyStrings.policyAuditVisibility.tr(),
            help: PolicyStrings.infoAuditVisibility.tr(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s12,
              children: <Widget>[
                Text(PolicyStrings.policyAuditVisibilityHint.tr(), style: context.type.body),
                AppSegmented<AuditVisibility>(
                  segments: <AppSegment<AuditVisibility>>[
                    AppSegment<AuditVisibility>(
                      value: AuditVisibility.byPermission,
                      label: PolicyStrings.policyAuditByPermission.tr(),
                    ),
                    AppSegment<AuditVisibility>(
                      value: AuditVisibility.ownerOnly,
                      label: PolicyStrings.policyAuditOwnerOnly.tr(),
                    ),
                  ],
                  value: _p.auditVisibility,
                  onChanged: (AuditVisibility v) => _set(_p.copyWith(auditVisibility: v)),
                ),
              ],
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: AppButton(
              key: const ValueKey<String>('policy_save'),
              label: PolicyStrings.policySave.tr(),
              isLoading: widget.s.busy,
              onPressed: can ? () => cubit.save(_p) : null,
            ),
          ),
        ],
      ),
    );
  }
}
