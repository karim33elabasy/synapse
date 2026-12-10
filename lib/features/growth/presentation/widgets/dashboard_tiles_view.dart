import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_delta_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_kpi_tile.dart';
import 'package:synapse/features/growth/domain/entities/dashboard_tiles.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';

/// The dashboard's tiles (FR-018), each opening the list behind it (FR-019).
enum GrowthTile {
  leads,
  bookings,
  arrivals,
  revenue,
  spend,
  roas,
  pending,
  recall,
  unanswered,
  whatsApp,
}

/// The ten tiles of FR-018 in their order (specs/019 T022, ui-contract "Growth dashboard"): each with its
/// explanation, the change against the period before, its split and an **Open** button to its list. A figure that
/// cannot be worked out shows a dash with the reason (FR-021). Spend and ROAS are built only when the tiles carry
/// them (reports.money_ads); with a branch they say "whole clinic" (FR-020).
class DashboardTilesView extends StatelessWidget {
  const DashboardTilesView({
    required this.tiles,
    required this.currency,
    required this.days,
    required this.onOpen,
    super.key,
  });

  final DashboardTiles tiles;
  final String currency;

  /// The period's length (the change chips compare with the same number of days before).
  final int days;
  final void Function(GrowthTile tile) onOpen;

  static String _dash(TileDash d) => switch (d) {
    TileDash.adsNotConnected => GrowthStrings.dashAdsNotConnected,
    TileDash.needsInternet => GrowthStrings.dashNeedsInternet,
    TileDash.notRead => GrowthStrings.dashNotRead,
    TileDash.notConnected => GrowthStrings.dashNotConnected,
  }.tr();

  static String _quality(String? q) => switch (q) {
    'high' => GrowthStrings.qualityHigh,
    'medium' => GrowthStrings.qualityMedium,
    'low' => GrowthStrings.qualityLow,
    _ => GrowthStrings.qualityUnknown,
  }.tr();

  Widget _tile(
    BuildContext context,
    GrowthTile kind, {
    required String label,
    required String help,
    required TileValue value,
    required String Function(int v) format,
    bool? goodWhenUp,
    List<String> lines = const <String>[],
  }) {
    final int? now = value.current;
    final TileDash? dash = value.dash;
    return _TileBox(
      tile: AppKpiTile(
        key: ValueKey<String>('growth_tile_${kind.name}'),
        label: label,
        help: help,
        value: dash != null || now == null ? AppFormat.emptyValue : format(now),
        mark: dash != null || now == null || value.previous == null
            ? null
            : AppDeltaChip(
                current: now,
                previous: value.previous!,
                goodWhenUp: goodWhenUp,
                format: format,
                help: GrowthStrings.deltaVsBefore.counted(days),
              ),
        footer: _Footer(
          lines: <String>[if (dash != null) _dash(dash), ...lines],
          openKey: 'growth_tile_open_${kind.name}',
          onOpen: () => onOpen(kind),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DashboardTiles d = tiles;
    String n(int v) => GrowthFormat.count(v);
    String m(int v) => GrowthFormat.money(v, currency);
    final String whole = GrowthStrings.wholeClinic.tr();
    final Map<LeadSource, int> by = d.leadsBySource;
    final WhatsAppHealth? wa = d.whatsApp;
    return Wrap(
      spacing: AppSizes.s12,
      runSpacing: AppSizes.s12,
      children: <Widget>[
        _tile(
          context,
          GrowthTile.leads,
          label: GrowthStrings.tileLeads.tr(),
          help: GrowthStrings.tileLeadsHelp.tr(),
          value: d.leads,
          format: n,
          goodWhenUp: true,
          lines: <String>[
            GrowthStrings.tileLeadsSplit.tr(
              args: <String>[for (final LeadSource s in LeadSource.values) n(by[s] ?? 0)],
            ),
          ],
        ),
        _tile(
          context,
          GrowthTile.bookings,
          label: GrowthStrings.tileBookings.tr(),
          help: GrowthStrings.tileBookingsHelp.tr(),
          value: d.bookings,
          format: n,
          goodWhenUp: true,
          lines: <String>[
            GrowthStrings.tileNewExisting.tr(
              args: <String>[n(d.bookingsNew), n(d.bookingsExisting)],
            ),
            if (d.bookingsCancelled > 0)
              GrowthStrings.tileCancelled.tr(args: <String>[n(d.bookingsCancelled)]),
          ],
        ),
        _tile(
          context,
          GrowthTile.arrivals,
          label: GrowthStrings.tileArrivals.tr(),
          help: GrowthStrings.tileArrivalsHelp.tr(),
          value: d.arrivals,
          format: n,
          goodWhenUp: true,
          lines: <String>[
            GrowthStrings.tileNewExisting.tr(
              args: <String>[n(d.arrivalsNew), n(d.arrivalsExisting)],
            ),
          ],
        ),
        _tile(
          context,
          GrowthTile.revenue,
          label: GrowthStrings.tileRevenue.tr(),
          help: GrowthStrings.tileRevenueHelp.tr(),
          value: d.revenueMinor,
          format: m,
          goodWhenUp: true,
        ),
        if (d.spendMinor != null)
          _tile(
            context,
            GrowthTile.spend,
            label: GrowthStrings.tileSpend.tr(),
            help: GrowthStrings.tileSpendHelp.tr(),
            value: d.spendMinor!,
            format: m,
            lines: <String>[if (d.branchChosen) whole],
          ),
        if (d.roasX1000 != null)
          _tile(
            context,
            GrowthTile.roas,
            label: GrowthStrings.tileRoas.tr(),
            help: GrowthStrings.tileRoasHelp.tr(),
            value: d.roasX1000!,
            format: GrowthFormat.roas,
            goodWhenUp: true,
            lines: <String>[if (d.branchChosen) whole],
          ),
        _tile(
          context,
          GrowthTile.pending,
          label: GrowthStrings.tilePending.tr(),
          help: GrowthStrings.tilePendingHelp.tr(),
          value: d.pendingMinor == null
              ? const TileValue.dash(TileDash.notRead)
              : TileValue(current: d.pendingMinor),
          format: m,
          lines: <String>[
            GrowthStrings.tilePendingSplit.tr(
              args: <String>[GrowthFormat.moneyOrDash(d.debtsMinor, currency), m(d.plannedMinor)],
            ),
            if (d.plannedWithoutItem > 0)
              GrowthStrings.tilePlannedNoItem.counted(
                d.plannedWithoutItem,
                args: <String>[n(d.plannedWithoutItem)],
              ),
          ],
        ),
        _tile(
          context,
          GrowthTile.recall,
          label: GrowthStrings.tileRecall.tr(),
          help: GrowthStrings.tileRecallHelp.tr(),
          value: d.recallNotBooked,
          format: n,
          goodWhenUp: false,
        ),
        _tile(
          context,
          GrowthTile.unanswered,
          label: GrowthStrings.tileUnanswered.tr(),
          help: GrowthStrings.tileUnansweredHelp.tr(),
          value: TileValue(current: d.waitingNow),
          format: (int v) => GrowthStrings.tileWaitingLate.tr(args: <String>[n(v), n(d.lateNow)]),
          lines: <String>[
            if (d.lateShare.dash != null)
              _dash(d.lateShare.dash!)
            else if (d.lateShare.current != null)
              GrowthStrings.tileLateShare.tr(
                args: <String>[
                  GrowthFormat.permille(d.lateShare.current!),
                  d.medianReplyMinutes == null
                      ? AppFormat.emptyValue
                      : GrowthFormat.minutes(d.medianReplyMinutes!),
                ],
              ),
          ],
        ),
        _tile(
          context,
          GrowthTile.whatsApp,
          label: GrowthStrings.tileWhatsApp.tr(),
          help: GrowthStrings.tileWhatsAppHelp.tr(),
          value: wa == null
              ? const TileValue.dash(TileDash.notConnected)
              : (wa.checkedAt == null
                    ? const TileValue.dash(TileDash.notRead)
                    : const TileValue(current: 0)),
          format: (_) => GrowthStrings.tileWaQuality.tr(
            args: <String>[_quality(wa?.quality), wa?.messagingLimit ?? AppFormat.emptyValue],
          ),
          lines: <String>[
            if (wa?.checkedAt != null)
              GrowthStrings.tileWaRead.tr(
                args: <String>[AppFormat.dateTime(wa!.checkedAt!, context.locale.languageCode)],
              ),
            if (d.branchChosen) whole,
          ],
        ),
      ],
    );
  }
}

class _TileBox extends StatelessWidget {
  const _TileBox({required this.tile});

  final Widget tile;

  @override
  Widget build(BuildContext context) => SizedBox(width: 248, child: tile);
}

class _Footer extends StatelessWidget {
  const _Footer({required this.lines, required this.openKey, required this.onOpen});

  final List<String> lines;
  final String openKey;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s4,
      children: <Widget>[
        for (final String l in lines) Text(l, maxLines: 2, overflow: TextOverflow.ellipsis),
        AppButton(
          key: ValueKey<String>(openKey),
          label: GrowthStrings.openList.tr(),
          help: GrowthStrings.tileOpenHelp.tr(),
          variant: AppButtonVariant.ghost,
          icon: AppIcons.chevronEnd(context),
          onPressed: onOpen,
        ),
      ],
    );
  }
}
