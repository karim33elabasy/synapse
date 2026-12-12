import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/licence/domain/entities/licence_period.dart';
import 'package:synapse/core/licence/domain/entities/licence_state.dart';
import 'package:synapse/core/licence/domain/entities/licence_view.dart';
import 'package:synapse/core/licence/presentation/licence_cubit.dart';
import 'package:synapse/core/licence/presentation/licence_text.dart';
import 'package:synapse/core/licence/presentation/renewal_sheet.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/error_strings.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/usecases/stream_cubit.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_row.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/features/settings/presentation/manager/licence_page_cubit.dart';

/// The Licence page (ui-contract §5). Everyone sees the state line; members who manage the
/// clinic also see the plan, dates, last server contact, the Renew button and the history.
class LicencePage extends StatelessWidget {
  const LicencePage({this.canSeeDetails = false, super.key});

  final bool canSeeDetails;

  static String stateLabel(LicenceView v) => switch (v.hasRow ? v.state : null) {
    LicenceState.trial => LicenceStrings.stateTrial.tr(),
    LicenceState.active => LicenceStrings.stateActive.tr(),
    LicenceState.grace => LicenceStrings.stateGrace.tr(),
    LicenceState.expired => LicenceStrings.stateExpired.tr(),
    LicenceState.suspended => LicenceStrings.stateSuspended.tr(),
    null => LicenceStrings.stateNone.tr(),
  };

  static AppTone stateTone(LicenceView v) => switch (v.hasRow ? v.state : null) {
    LicenceState.trial => AppTone.info,
    LicenceState.active => AppTone.success,
    LicenceState.grace => AppTone.warning,
    LicenceState.expired || LicenceState.suspended => AppTone.danger,
    null => AppTone.neutral,
  };

  static String planLabel(String plan) => switch (plan) {
    'monthly' => LicenceStrings.planMonthly.tr(),
    'yearly' => LicenceStrings.planYearly.tr(),
    'trial' => LicenceStrings.planTrial.tr(),
    _ => LicenceStrings.planCustom.tr(),
  };

  @override
  Widget build(BuildContext context) {
    final LicenceView view = context.select((LicenceCubit c) => c.state);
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
          title: LicenceStrings.pageTitle.tr(),
          primaryAction: canSeeDetails
              ? AppButton(
                  key: const ValueKey<String>('licence_renew'),
                  label: LicenceStrings.actionRenew.tr(),
                  onPressed: () => showRenewalSheet(context),
                )
              : null,
        ),
        Expanded(
          child: Align(
            alignment: AlignmentDirectional.topStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.formMax),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AppCard(
                    child: _Summary(view: view, canSeeDetails: canSeeDetails),
                  ),
                  if (canSeeDetails) ...<Widget>[
                    const SizedBox(height: AppSizes.s16),
                    const Expanded(child: _History()),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.view, required this.canSeeDetails});

  final LicenceView view;
  final bool canSeeDetails;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final DateTime? ends = view.endsOn;
    final int? left = view.daysLeft;
    final LicencePeriod? next = _nextPeriod(context);
    final String ended = ends == null
        ? '—'
        : left != null && left >= 0 && view.state != LicenceState.expired
        ? '${licenceDate(context, ends)} ${LicenceStrings.pageDaysLeft.tr(args: <String>[licenceDays(left)])}'
        : licenceDate(context, ends);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        AppInfoRow(
          key: const ValueKey<String>('licence_state'),
          label: LicenceStrings.pageState.tr(),
          value: LicencePage.stateLabel(view),
        ),
        if (canSeeDetails) ...<Widget>[
          if (view.period != null)
            AppInfoRow(
              key: const ValueKey<String>('licence_plan'),
              label: LicenceStrings.pagePlan.tr(),
              value: LicencePage.planLabel(view.period!.plan),
            ),
          if (ends != null)
            AppInfoRow(
              key: const ValueKey<String>('licence_ends'),
              label: LicenceStrings.pageEnds.tr(),
              value: ended,
            ),
          AppInfoRow(
            key: const ValueKey<String>('licence_last_connected'),
            label: LicenceStrings.pageLastConnected.tr(),
            value: view.serverSeenAt == null
                ? LicenceStrings.pageNeverConnected.tr()
                : '${AppFormat.date(view.serverSeenAt!.toLocal(), context.locale.languageCode)}, ${AppFormat.time(view.serverSeenAt!.toLocal(), context.locale.languageCode)}',
          ),
          if (next != null) ...<Widget>[
            const SizedBox(height: AppSizes.s8),
            Text(
              LicenceStrings.pageNextStarts.tr(args: <String>[licenceDate(context, next.startsOn)]),
              key: const ValueKey<String>('licence_next'),
              style: context.type.body.copyWith(color: c.textSecondary),
            ),
          ],
        ],
      ],
    );
  }

  /// A renewal already recorded that starts after the current period ends.
  LicencePeriod? _nextPeriod(BuildContext context) {
    final StreamState<List<LicencePeriod>> s =
        context.watch<LicencePageCubit?>()?.state ??
        const LoadingStreamState<List<LicencePeriod>>();
    if (s is! SuccessStreamState<List<LicencePeriod>>) {
      return null;
    }
    final DateTime? ends = view.endsOn;
    LicencePeriod? best;
    for (final LicencePeriod p in s.data) {
      if (ends != null &&
          p.startsOn.isAfter(ends) &&
          (best == null || p.startsOn.isBefore(best.startsOn))) {
        best = p;
      }
    }
    return best;
  }
}

class _History extends StatelessWidget {
  const _History();

  @override
  Widget build(BuildContext context) {
    final LicencePageCubit cubit = context.read<LicencePageCubit>();
    return BlocBuilder<LicencePageCubit, StreamState<List<LicencePeriod>>>(
      builder: (BuildContext context, StreamState<List<LicencePeriod>> state) {
        if (state is FailureStreamState<List<LicencePeriod>>) {
          return AppErrorState(
            message: state.failure.messageKey.tr(),
            retryLabel: ErrorStrings.tryAgain.tr(),
            onRetry: cubit.watch,
          );
        }
        if (state is! SuccessStreamState<List<LicencePeriod>>) {
          return const AppSkeleton(rows: 3);
        }
        final List<LicencePeriod> rows = state.data;
        if (rows.isEmpty) {
          return AppEmptyState(
            icon: AppIcons.calendar,
            title: LicenceStrings.pageNoHistory.tr(),
            body: LicenceStrings.pageNoHistoryBody.tr(),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(LicenceStrings.pageHistory.tr(), style: context.type.title),
            const SizedBox(height: AppSizes.s8),
            Expanded(
              child: AppTable<LicencePeriod>(
                items: rows,
                idOf: (LicencePeriod p) => p.id,
                onOpen: (LicencePeriod _) {},
                columns: <AppTableColumn<LicencePeriod>>[
                  AppTableColumn<LicencePeriod>(
                    label: LicenceStrings.pageColPeriod.tr(),
                    flex: 3,
                    cell: (BuildContext c, LicencePeriod p) => Text(
                      '${licenceDate(c, p.startsOn)} – ${licenceDate(c, p.endsOn)}',
                      style: c.type.body,
                    ),
                  ),
                  AppTableColumn<LicencePeriod>(
                    label: LicenceStrings.pageColStatus.tr(),
                    flex: 2,
                    cell: (BuildContext c, LicencePeriod p) => Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: AppStatusChip(
                        label: _statusLabel(p.status),
                        tone: _statusTone(p.status),
                      ),
                    ),
                  ),
                  AppTableColumn<LicencePeriod>(
                    label: LicenceStrings.pageColAmount.tr(),
                    flex: 2,
                    endAligned: true,
                    cell: (BuildContext c, LicencePeriod p) => p.amountMinor == null
                        ? Text(LicenceStrings.pageNoAmount.tr(), style: c.type.body)
                        : AppMoney(Money(p.amountMinor!, CurrencyCode.of(p.currency))),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  static String _statusLabel(String s) => switch (LicenceState.tryParse(s)) {
    LicenceState.trial => LicenceStrings.stateTrial.tr(),
    LicenceState.active => LicenceStrings.stateActive.tr(),
    LicenceState.grace => LicenceStrings.stateGrace.tr(),
    LicenceState.expired => LicenceStrings.stateExpired.tr(),
    LicenceState.suspended => LicenceStrings.stateSuspended.tr(),
    null => s,
  };

  static AppTone _statusTone(String s) => switch (LicenceState.tryParse(s)) {
    LicenceState.trial => AppTone.info,
    LicenceState.active => AppTone.success,
    LicenceState.grace => AppTone.warning,
    LicenceState.expired || LicenceState.suspended => AppTone.danger,
    null => AppTone.neutral,
  };
}
