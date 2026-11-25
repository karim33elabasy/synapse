import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/presentation/manager/dashboard_cubit.dart';
import 'package:synapse/features/growth/presentation/manager/growth_filter_cubit.dart';
import 'package:synapse/features/growth/presentation/widgets/dashboard_tiles_view.dart';

/// "At a glance": the dashboard's tiles in their five states (loading, error, needs the internet, not allowed,
/// full; specs/019 T022). Needs a [DashboardCubit].
class DashboardSection extends StatelessWidget {
  const DashboardSection({required this.currency, required this.onOpenTile, super.key});

  final String currency;
  final void Function(GrowthTile tile, DashboardTiles tiles, GrowthFilter filter) onOpenTile;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<DashboardCubit, DashboardState>(
      builder: (BuildContext context, DashboardState s) {
        final Failure? f = s.failure;
        final DashboardTiles? tiles = s.tiles;
        final Widget body;
        if (f is NotAllowedFailure) {
          body = AppEmptyState(icon: AppIcons.info, title: GrowthStrings.notAllowed.tr());
        } else if (f is NeedsInternetFailure) {
          body = AppEmptyState(
            icon: AppIcons.syncOffline,
            title: GrowthStrings.dashNeedsInternet.tr(),
          );
        } else if (f != null && tiles == null) {
          body = AppErrorState(
            message: GrowthStrings.errorTitle.tr(),
            retryLabel: GrowthStrings.errorRetry.tr(),
            onRetry: context.read<DashboardCubit>().retry,
          );
        } else if (tiles == null) {
          body = Semantics(label: GrowthStrings.loading.tr(), child: const AppSkeleton(rows: 4));
        } else {
          body = DashboardTilesView(
            tiles: tiles,
            currency: currency,
            days: s.filter.period.days,
            onOpen: (GrowthTile t) => onOpenTile(t, tiles, s.filter),
          );
        }
        return Column(
          key: const ValueKey<String>('growth_dashboard_tiles'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSizes.s8,
          children: <Widget>[
            Text(GrowthStrings.tilesTitle.tr(), style: context.type.title),
            body,
          ],
        );
      },
    );
  }
}
