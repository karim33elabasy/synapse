import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/settings_strings.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/sites/domain/entities/site_growth.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/presentation/manager/site_growth_cubit.dart';

/// Settings › Websites › Tracking (specs/024 T044): the Meta pixel number (digits only), one plain status line (on, or
/// off and why, test mode), the pages that carry a health word, and a short note on Meta's health-data limits. Saving
/// needs `sites.publish` and a connection.
class SiteTrackingTab extends StatelessWidget {
  const SiteTrackingTab({required this.overview, required this.online, super.key});

  final SiteOverview overview;
  final bool online;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SiteGrowthCubit, SiteGrowthState>(
      builder: (BuildContext context, SiteGrowthState s) {
        final SiteTracking? t = s.tracking;
        if (t == null && s.trackingFailure == null) {
          return const AppSkeleton(rows: 3);
        }
        if (t == null) {
          return AppErrorState(
            message: SitesStrings.trackFailed.tr(),
            retryLabel: SitesStrings.retry.tr(),
            onRetry: context.read<SiteGrowthCubit>().loadTracking,
          );
        }
        final SiteGrowthCubit cubit = context.read<SiteGrowthCubit>();
        return _Pixel(
          t: t,
          busy: s.busy == GrowthBusy.write,
          can: cubit.canPublish && online && overview.asOf == null && s.busy == null,
          canEdit: cubit.canPublish,
          online: online,
          lang: context.locale.languageCode,
          pages: overview.pages,
        );
      },
    );
  }
}

class _Pixel extends StatefulWidget {
  const _Pixel({
    required this.t,
    required this.busy,
    required this.can,
    required this.canEdit,
    required this.online,
    required this.lang,
    required this.pages,
  });

  final SiteTracking t;
  final bool busy;
  final bool can;
  final bool canEdit;
  final bool online;
  final String lang;
  final List<SitePage> pages;

  @override
  State<_Pixel> createState() => _PixelState();
}

class _PixelState extends State<_Pixel> {
  late final TextEditingController _pixel = TextEditingController(text: widget.t.pixelId ?? '');

  @override
  void dispose() {
    _pixel.dispose();
    super.dispose();
  }

  static String _reason(String? code) => switch (code) {
    'no_pixel' => SitesStrings.pxOffNoPixel,
    'ads_not_connected' => SitesStrings.pxOffNotConnected,
    'ads_sample' => SitesStrings.pxOffSample,
    'ads_off' => SitesStrings.pxOffAdsOff,
    'ads_broken' => SitesStrings.pxOffBroken,
    _ => SitesStrings.pxOffOther,
  };

  @override
  Widget build(BuildContext context) {
    final SiteGrowthCubit cubit = context.read<SiteGrowthCubit>();
    final AppColors c = context.colors;
    final SiteTracking t = widget.t;
    final bool valid = SiteGrowthCubit.validPixel(_pixel.text);
    final bool changed = SiteGrowthCubit.cleanPixel(_pixel.text) != t.pixelId;
    final String hint = SettingsStrings.needsInternetHint.tr();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppSection(
          key: const ValueKey<String>('sites_pixel'),
          title: SitesStrings.pxTitle.tr(),
          description: SitesStrings.pxIntro.tr(),
          icon: AppIcons.pulse,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              AppTextField(
                key: const ValueKey<String>('sites_pixel_field'),
                controller: _pixel,
                label: SitesStrings.pxLabel.tr(),
                description: SitesStrings.pxHelp.tr(),
                kind: AppTextFieldKind.number,
                ltr: true,
                maxLength: 20,
                enabled: widget.canEdit,
                errorText: valid ? null : SitesStrings.pxBad.tr(),
                onChanged: (String _) => setState(() {}),
              ),
              Wrap(
                spacing: AppSizes.s8,
                runSpacing: AppSizes.s8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: <Widget>[
                  // One state line: in test mode (the pixel is on, but only for test events) it says that and nothing
                  // else, so "On" and "nothing is sent" never stand side by side.
                  if (t.on && t.testMode)
                    AppStatusChip(
                      key: const ValueKey<String>('sites_pixel_test'),
                      label: SitesStrings.pxTest.tr(),
                      tone: AppTone.warning,
                    )
                  else
                    AppStatusChip(
                      key: const ValueKey<String>('sites_pixel_state'),
                      label: t.on
                          ? SitesStrings.pxOn.tr()
                          : SitesStrings.pxOff.tr(args: <String>[_reason(t.offReason).tr()]),
                      tone: t.on ? AppTone.success : AppTone.neutral,
                    ),
                ],
              ),
              if (widget.canEdit)
                Wrap(
                  spacing: AppSizes.s8,
                  runSpacing: AppSizes.s8,
                  children: <Widget>[
                    AppButton(
                      key: const ValueKey<String>('sites_pixel_save'),
                      label: SitesStrings.pxSave.tr(),
                      isLoading: widget.busy,
                      onPressed: widget.can && valid && changed
                          ? () => cubit.savePixel(_pixel.text)
                          : null,
                      disabledReason: widget.online ? null : hint,
                    ),
                    if (t.pixelId != null)
                      AppButton(
                        key: const ValueKey<String>('sites_pixel_clear'),
                        label: SitesStrings.pxClear.tr(),
                        variant: AppButtonVariant.ghost,
                        onPressed: widget.can
                            ? () async {
                                _pixel.clear();
                                await cubit.savePixel('');
                                if (mounted) {
                                  setState(() {});
                                }
                              }
                            : null,
                        disabledReason: widget.online ? null : hint,
                      ),
                  ],
                ),
            ],
          ),
        ),
        if (t.riskyPages.isNotEmpty)
          AppSection(
            key: const ValueKey<String>('sites_pixel_risky'),
            title: SitesStrings.pxRiskyTitle.tr(),
            description: SitesStrings.pxRiskyBody.tr(),
            icon: AppIcons.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                for (final RiskyPage r in t.riskyPages)
                  Text(
                    SitesStrings.pxRiskyRow.tr(
                      args: <String>[
                        widget.pages
                                .where((SitePage p) => p.slug == r.slug)
                                .firstOrNull
                                ?.titleIn(widget.lang) ??
                            r.slug,
                        r.word,
                      ],
                    ),
                    style: context.type.body.copyWith(color: c.textPrimary),
                  ),
              ],
            ),
          ),
        Text(
          SitesStrings.pxLimits.tr(),
          key: const ValueKey<String>('sites_pixel_limits'),
          style: context.type.caption.copyWith(color: c.textSecondary),
        ),
      ],
    );
  }
}
