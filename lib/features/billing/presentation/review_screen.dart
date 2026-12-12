import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/rules/review_rules.dart';
import 'package:synapse/features/billing/presentation/manager/review_cubit.dart';
import 'package:synapse/features/billing/presentation/widgets/billing_reasons.dart';

String reviewRuleLabel(ReviewRule r) => switch (r) {
  ReviewRule.overDiscountLimit => BillingStrings.ruleOverDiscount,
  ReviewRule.noPermission => BillingStrings.ruleNoPermission,
  ReviewRule.memberDisabled => BillingStrings.ruleMemberDisabled,
  ReviewRule.overRefund => BillingStrings.ruleOverRefund,
  ReviewRule.voidWithPayments => BillingStrings.ruleVoidWithPayments,
  ReviewRule.licenceExpired => BillingStrings.ruleLicenceExpired,
  ReviewRule.totalsMismatch => BillingStrings.ruleTotalsMismatch,
  ReviewRule.lateEntry => CashStrings.ruleLate,
  ReviewRule.cashDifference => CashStrings.ruleDifference,
  ReviewRule.expectedMismatch => CashStrings.ruleExpectedMismatch,
  ReviewRule.approvalInvalid => BillingStrings.ruleApprovalInvalid,
  ReviewRule.paymentAccountMismatch => MoneySettingsStrings.ruleAccountMismatch,
  ReviewRule.clockBackdated => BillingStrings.ruleClockBackdated,
  ReviewRule.clockFuture => BillingStrings.ruleClockFuture,
  ReviewRule.overPayoutLimit => BillingStrings.ruleOverPayoutLimit,
  ReviewRule.noPayOrder => BillingStrings.ruleNoPayOrder,
  ReviewRule.accountNotAllowed => BillingStrings.ruleAccountNotAllowed,
  ReviewRule.badReversal => BillingStrings.ruleBadReversal,
  ReviewRule.overExpenseLimit => BillingStrings.ruleOverExpenseLimit,
  ReviewRule.instalmentDouble => BillingStrings.ruleInstalmentDouble,
}.tr();

/// The owner's "To review" screen (specs/005 ui-contract): each money entry the server kept although it
/// broke a rule, with Accept and Reverse. Deciding needs the internet; the list works offline.
class ReviewScreen extends StatelessWidget {
  const ReviewScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return BlocBuilder<ReviewCubit, ReviewState>(
      builder: (BuildContext context, ReviewState s) {
        final ReviewCubit cubit = context.read<ReviewCubit>();
        final CurrencyCode cur = CurrencyCode.of(s.currency);
        final String lang = context.locale.languageCode;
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
              title: BillingStrings.reviewTitle.tr(),
              subtitle: BillingStrings.reviewIntro.tr(),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppSegmented<bool>(
                segments: <AppSegment<bool>>[
                  AppSegment<bool>(value: false, label: BillingStrings.reviewOpen.tr()),
                  AppSegment<bool>(value: true, label: BillingStrings.reviewDecided.tr()),
                ],
                value: s.showDecided,
                onChanged: cubit.showDecided,
              ),
            ),
            const SizedBox(height: AppSizes.s12),
            if (s.failure != null)
              Padding(
                padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
                child: Text(
                  s.failure!.messageKey.tr(),
                  style: context.type.body.copyWith(color: c.danger),
                ),
              ),
            Expanded(
              child: s.shown.isEmpty
                  ? AppEmptyState(
                      icon: AppIcons.checkCircle,
                      title: BillingStrings.reviewEmpty.tr(),
                    )
                  : ListView(
                      children: <Widget>[
                        for (final ReviewFlagEntity f in s.shown)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s12),
                            child: AppCard(
                              key: ValueKey<String>('flag_${f.id}'),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                spacing: AppSizes.s8,
                                children: <Widget>[
                                  Row(
                                    children: <Widget>[
                                      Expanded(
                                        child: Text(
                                          reviewRuleLabel(f.rule),
                                          style: context.type.subtitle,
                                        ),
                                      ),
                                      if (f.isOpen &&
                                          f.ageDays(DateTime.now()) >= ReviewRules.agedAfterDays)
                                        Padding(
                                          padding: const EdgeInsetsDirectional.only(
                                            end: AppSizes.s8,
                                          ),
                                          child: AppStatusChip(
                                            key: ValueKey<String>('aged_${f.id}'),
                                            label: BillingStrings.reviewWaitingDays.counted(
                                              f.ageDays(DateTime.now()),
                                            ),
                                            tone: AppTone.warning,
                                          ),
                                        ),
                                      if (!f.isOpen)
                                        AppStatusChip(
                                          label:
                                              (f.status == 'accepted'
                                                      ? BillingStrings.reviewAccepted
                                                      : BillingStrings.reviewReversed)
                                                  .tr(),
                                          tone: f.status == 'accepted'
                                              ? AppTone.success
                                              : AppTone.warning,
                                        ),
                                    ],
                                  ),
                                  Text(
                                    <String>[
                                      f.label,
                                      if (f.amountMinor != 0)
                                        MoneyFormat.amount(Money(f.amountMinor, cur)),
                                      AppFormat.dateTime(f.createdAt, lang),
                                      if (f.memberName.isNotEmpty)
                                        BillingStrings.reviewBy.tr(
                                          args: <String>[memberNameLabel(f.memberName)],
                                        ),
                                    ].where((String t) => t.isNotEmpty).join(' · '),
                                    style: context.type.body,
                                  ),
                                  if ((f.reason ?? '').isNotEmpty)
                                    Text(
                                      f.reason!,
                                      style: context.type.caption.copyWith(color: c.textMuted),
                                    ),
                                  if (f.isOpen && f.held)
                                    Text(
                                      BillingStrings.reviewHeldNote.tr(),
                                      key: ValueKey<String>('held_${f.id}'),
                                      style: context.type.caption.copyWith(color: c.warning),
                                    ),
                                  if (f.isOpen && !cubit.canDecide)
                                    Text(
                                      BillingStrings.reviewReadOnly.tr(),
                                      key: ValueKey<String>('readonly_${f.id}'),
                                      style: context.type.caption.copyWith(color: c.textMuted),
                                    ),
                                  if (f.isOpen && cubit.canDecide && !cubit.mayDecide(f))
                                    Text(
                                      BillingStrings.reviewOwnOperation.tr(),
                                      key: ValueKey<String>('own_${f.id}'),
                                      style: context.type.caption.copyWith(color: c.textMuted),
                                    ),
                                  if (f.decidedBySamePerson)
                                    Text(
                                      BillingStrings.reviewSamePerson.tr(),
                                      key: ValueKey<String>('same_${f.id}'),
                                      style: context.type.caption.copyWith(color: c.warning),
                                    ),
                                  if (f.isOpen && cubit.mayDecide(f) && !f.canReverse)
                                    Text(
                                      BillingStrings.reviewNoReverse.tr(),
                                      key: ValueKey<String>('no_reverse_${f.id}'),
                                      style: context.type.caption.copyWith(color: c.textMuted),
                                    ),
                                  if (f.isOpen && cubit.mayDecide(f))
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      spacing: AppSizes.s8,
                                      children: <Widget>[
                                        if (f.canReverse)
                                          AppButton(
                                            key: ValueKey<String>('reverse_${f.id}'),
                                            label:
                                                (f.held
                                                        ? BillingStrings.reviewReject
                                                        : BillingStrings.reviewReverse)
                                                    .tr(),
                                            variant: AppButtonVariant.secondary,
                                            onPressed: s.busy
                                                ? null
                                                : () => _reverse(context, cubit, f),
                                          ),
                                        AppButton(
                                          key: ValueKey<String>('accept_${f.id}'),
                                          label: BillingStrings.reviewAccept.tr(),
                                          isLoading: s.busy,
                                          onPressed: s.busy ? null : () => cubit.accept(f),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _reverse(BuildContext context, ReviewCubit cubit, ReviewFlagEntity f) async {
    final MoneyReason? r = await pickMoneyReason(
      context,
      title: (f.held ? BillingStrings.reviewReject : BillingStrings.reviewReverseTitle).tr(),
      confirmLabel: (f.held ? BillingStrings.reviewReject : BillingStrings.reviewReverse).tr(),
      reasons: const <Reason>[],
      list: 'void',
    );
    if (r != null) {
      await cubit.reverse(f, r.text);
    }
  }
}
