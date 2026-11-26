import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/presentation/manager/earned_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/roas_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/dashboard_section.dart';
import 'package:synapse/features/growth/presentation/widgets/dashboard_tiles_view.dart';
import 'package:synapse/features/growth/presentation/widgets/earned_card.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_alerts_strip.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_filter_bar.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_suggestions_section.dart';
import 'package:synapse/features/growth/presentation/widgets/roas_card.dart';

/// Reports › Growth (`/reports/growth`, specs/019 T018, T022, ui-contract "Growth dashboard"): the period and branch
/// bar, for `reports.money_ads` the "Synapse earned you" card, and the ten tiles. Needs a [GrowthFilterCubit], a
/// `DashboardCubit` and, when [showMoney], an [EarnedCubit]; the alerts (T034) sit above the tiles and the
/// suggestions (T036) under them.
class GrowthScreen extends StatelessWidget {
  const GrowthScreen({
    required this.today,
    required this.currency,
    required this.showMoney,
    required this.onOpenEarned,
    required this.onOpenTile,
    this.onOpenAlert,
    this.onOpenSuggestion,
    this.canManageFlows = false,
    this.branches = const <GrowthBranch>[],
    this.onOpenAdToCash,
    super.key,
  });

  /// The clinic's day today.
  final DateTime today;
  final String currency;

  /// The member holds `reports.money_ads`: only then is the card built (FR-003, FR-004), not merely hidden.
  final bool showMoney;
  final VoidCallback onOpenEarned;

  /// Opens the list behind a tile with the same period and branch (FR-019).
  final void Function(GrowthTile tile, DashboardTiles tiles, GrowthFilter filter) onOpenTile;
  final List<GrowthBranch> branches;

  /// Opens an alert's place (its route); null when the alerts are not shown (no GrowthAlertsCubit above).
  final ValueChanged<String>? onOpenAlert;

  /// Opens a suggestion's place (its route); null when the suggestions are not shown (no GrowthSuggestionsCubit
  /// above).
  final ValueChanged<String>? onOpenSuggestion;

  /// automation.manage: a suggestion's "Turn on" opens the paused flow.
  final bool canManageFlows;

  /// Opens From ad to cash from the ROAS card (specs/023); null hides the button.
  final VoidCallback? onOpenAdToCash;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        AppPageHeader(
          title: GrowthStrings.entryDashboard.tr(),
          subtitle: GrowthStrings.entryDashboardHelp.tr(),
          help: GrowthStrings.sectionHelp.tr(),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: AppSizes.s24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s16,
              children: <Widget>[
                BlocBuilder<GrowthFilterCubit, GrowthFilter>(
                  builder: (BuildContext context, GrowthFilter f) => GrowthFilterBar(
                    filter: f,
                    today: today,
                    cubit: context.read<GrowthFilterCubit>(),
                    branches: branches,
                  ),
                ),
                if (showMoney) _EarnedSection(currency: currency, onOpenEarned: onOpenEarned),
                if (showMoney && _RoasSection._maybe(context) != null)
                  _RoasSection(currency: currency, onOpen: onOpenAdToCash),
                if (onOpenAlert != null)
                  GrowthAlertsStrip(currency: currency, onOpen: onOpenAlert!),
                DashboardSection(currency: currency, onOpenTile: onOpenTile),
                if (onOpenSuggestion != null)
                  GrowthSuggestionsSection(
                    currency: currency,
                    onOpen: onOpenSuggestion!,
                    canManageFlows: canManageFlows,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _EarnedSection extends StatelessWidget {
  const _EarnedSection({required this.currency, required this.onOpenEarned});

  final String currency;
  final VoidCallback onOpenEarned;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<EarnedCubit, EarnedState>(
      builder: (BuildContext context, EarnedState s) {
        final Failure? f = s.failure;
        if (f is NeedsInternetFailure) {
          return AppEmptyState(
            key: const ValueKey<String>('growth_earned_needs_internet'),
            icon: AppIcons.syncOffline,
            title: GrowthStrings.dashNeedsInternet.tr(),
            body: GrowthStrings.periodHelp.tr(),
          );
        }
        if (f is NotAllowedFailure) {
          return AppEmptyState(icon: AppIcons.info, title: GrowthStrings.notAllowed.tr());
        }
        if (f != null) {
          return AppErrorState(
            message: GrowthStrings.errorTitle.tr(),
            retryLabel: GrowthStrings.errorRetry.tr(),
            onRetry: context.read<EarnedCubit>().retry,
          );
        }
        if (s.card == null) {
          return Semantics(label: GrowthStrings.loading.tr(), child: const AppSkeleton(rows: 4));
        }
        return EarnedCardView(
          card: s.card!,
          periodLabel: GrowthFormat.period(s.filter.period, context.locale.languageCode),
          currency: currency,
          onOpenDetail: onOpenEarned,
        );
      },
    );
  }
}

/// The plain ROAS card (specs/023 US4), when the route provided a [RoasCubit] (reports.money_ads).
class _RoasSection extends StatelessWidget {
  const _RoasSection({required this.currency, this.onOpen});

  final String currency;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final RoasCubit? cubit = _maybe(context);
    if (cubit == null) {
      return const SizedBox.shrink();
    }
    return BlocBuilder<RoasCubit, RoasState>(
      bloc: cubit,
      builder: (BuildContext context, RoasState s) {
        if (s.failure is NotAllowedFailure) {
          return const SizedBox.shrink();
        }
        if (s.failure != null && s.card == null) {
          return AppErrorState(
            message: GrowthStrings.errorTitle.tr(),
            retryLabel: GrowthStrings.errorRetry.tr(),
            onRetry: cubit.retry,
          );
        }
        if (s.card == null) {
          return Semantics(label: GrowthStrings.loading.tr(), child: const AppSkeleton(rows: 3));
        }
        return RoasCardView(
          card: s.card!,
          periodLabel: GrowthFormat.period(s.filter.period, context.locale.languageCode),
          currency: currency,
          onOpenDetail: onOpen,
        );
      },
    );
  }

  static RoasCubit? _maybe(BuildContext context) {
    try {
      return BlocProvider.of<RoasCubit>(context);
    } on Object {
      return null;
    }
  }
}
