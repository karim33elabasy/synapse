import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/presentation/manager/site_growth_cubit.dart';
import 'package:synapse/features/sites/presentation/manager/sites_cubit.dart';

/// "Try two versions" on the landing pages (specs/024 T041): a second version B opens in the editor; the verdict comes
/// from the report (visits and bookings of each version, and what it was judged by); "Keep A" / "Keep B" asks first
/// (the other version is archived, the winner goes live at the next publish), then offers to publish. Needs
/// `sites.publish` to act and a connection; everyone with `sites.view` sees the verdict.
class SiteAbCard extends StatelessWidget {
  const SiteAbCard({required this.overview, required this.online, super.key});

  final SiteOverview overview;
  final bool online;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SiteGrowthCubit, SiteGrowthState>(
      builder: (BuildContext context, SiteGrowthState s) {
        final List<SitePage> landing = basePages(overview.pages)
            .where((SitePage p) => p.isLanding)
            .toList();
        if (landing.isEmpty) {
          return const SizedBox.shrink();
        }
        final String lang = context.locale.languageCode;
        final bool can =
            context.read<SiteGrowthCubit>().canPublish &&
            online &&
            overview.asOf == null &&
            s.busy != GrowthBusy.write;
        return AppSection(
          key: const ValueKey<String>('sites_ab'),
          title: SitesStrings.abTitle.tr(),
          description: SitesStrings.abIntro.tr(),
          icon: AppIcons.stepSplit,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s16,
            children: <Widget>[
              for (final SitePage p in landing)
                _AbRow(
                  page: p,
                  lang: lang,
                  test: s.report?.ab
                      .where(
                        (AbTest t) => t.pageSlug == p.slug && !t.archived && t.variantSlug != null,
                      )
                      .firstOrNull,
                  can: can,
                  online: online,
                  busy: s.busy == GrowthBusy.write,
                ),
            ],
          ),
        );
      },
    );
  }
}

class _AbRow extends StatelessWidget {
  const _AbRow({
    required this.page,
    required this.lang,
    required this.test,
    required this.can,
    required this.online,
    required this.busy,
  });

  final SitePage page;
  final String lang;
  final AbTest? test;
  final bool can;
  final bool online;
  final bool busy;

  Future<void> _try(BuildContext context) async {
    final SiteGrowthCubit growth = context.read<SiteGrowthCubit>();
    final SitesCubit sites = context.read<SitesCubit>();
    final String? slug = await growth.tryVariant(page.slug);
    if (slug != null) {
      await sites.start();
      await sites.edit(page: slug);
    }
  }

  Future<void> _keep(BuildContext context, String winner) async {
    final SiteGrowthCubit growth = context.read<SiteGrowthCubit>();
    final SitesCubit sites = context.read<SitesCubit>();
    final bool a = winner == 'a';
    final bool ok = await showAppConfirm(
      context,
      title: (a ? SitesStrings.abKeepATitle : SitesStrings.abKeepBTitle).tr(),
      body: (a ? SitesStrings.abKeepABody : SitesStrings.abKeepBBody).tr(),
      confirmLabel: (a ? SitesStrings.abKeepA : SitesStrings.abKeepB).tr(),
      cancelLabel: CommonStrings.cancel.tr(),
    );
    if (!ok || !await growth.pickVariant(page.slug, winner)) {
      return;
    }
    await sites.start();
    if (!context.mounted) {
      return;
    }
    final bool publish = await showAppConfirm(
      context,
      title: SitesStrings.abPickedTitle.tr(),
      body: SitesStrings.abPickedBody.tr(),
      confirmLabel: SitesStrings.publish.tr(),
      cancelLabel: SitesStrings.abLater.tr(),
    );
    if (publish) {
      await sites.publish();
    }
  }

  String _verdict(AbTest t) => switch (t.verdict) {
    AbVerdict.notEnoughData => SitesStrings.abNotEnough.counted(t.minVisits),
    AbVerdict.a => SitesStrings.abWinA.tr(),
    AbVerdict.b => SitesStrings.abWinB.tr(),
    AbVerdict.noClearWinner => SitesStrings.abNoClear.tr(),
  };

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AbTest? t = test;
    final String hint = SettingsStrings.needsInternetHint.tr();
    return Container(
      key: ValueKey<String>('sites_ab_${page.slug}'),
      padding: const EdgeInsets.all(AppSizes.s12),
      decoration: BoxDecoration(
        border: Border.all(color: c.border),
        borderRadius: BorderRadius.circular(AppSizes.rMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          Text(page.titleIn(lang), style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
          if (t == null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: ValueKey<String>('sites_ab_try_${page.slug}'),
                label: SitesStrings.abTry.tr(),
                icon: AppIcons.stepSplit,
                variant: AppButtonVariant.secondary,
                onPressed: can ? () => _try(context) : null,
                disabledReason: online ? null : hint,
              ),
            )
          else ...<Widget>[
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                AppStatusChip(
                  key: ValueKey<String>('sites_ab_verdict_${page.slug}'),
                  label: _verdict(t),
                  tone: switch (t.verdict) {
                    AbVerdict.a || AbVerdict.b => AppTone.success,
                    AbVerdict.noClearWinner => AppTone.warning,
                    AbVerdict.notEnoughData => AppTone.neutral,
                  },
                ),
                if (t.basis != null)
                  Text(
                    (t.basis == 'bookings'
                            ? SitesStrings.abBasisBookings
                            : SitesStrings.abBasisLeads)
                        .tr(),
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
              ],
            ),
            for (final AbVariant v in t.variants)
              Text(
                '${(v.variant == 'b' ? SitesStrings.variantB : SitesStrings.variantA).tr()}: '
                '${SitesStrings.abRow.counted(v.visits, args: <String>['${v.visits}', '${v.leads}', '${v.booked}'])}',
                style: context.type.body.copyWith(color: c.textSecondary),
              ),
            if (context.read<SiteGrowthCubit>().canPublish)
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                children: <Widget>[
                  AppButton(
                    key: ValueKey<String>('sites_ab_keep_a_${page.slug}'),
                    label: SitesStrings.abKeepA.tr(),
                    variant: AppButtonVariant.secondary,
                    isLoading: busy,
                    onPressed: can ? () => _keep(context, 'a') : null,
                    disabledReason: online ? null : hint,
                  ),
                  AppButton(
                    key: ValueKey<String>('sites_ab_keep_b_${page.slug}'),
                    label: SitesStrings.abKeepB.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: can ? () => _keep(context, 'b') : null,
                    disabledReason: online ? null : hint,
                  ),
                ],
              ),
          ],
        ],
      ),
    );
  }
}
