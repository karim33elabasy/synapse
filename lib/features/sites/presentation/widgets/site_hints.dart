import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';

/// The two ways the website and Online booking can disagree (specs/024 `site_get`: `pages[].has_booking`,
/// `online_booking.doctors`): doctors are offered online but no page has the booking section, or a page has it
/// and no doctor is offered. Nothing when they agree.
class SiteBookingHint extends StatelessWidget {
  const SiteBookingHint({required this.overview, super.key});

  final SiteOverview overview;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final int doctors = overview.onlineBooking.doctors;
    final bool section = overview.hasBookingSection;
    if (doctors > 0 && !section) {
      return AppBanner(
        key: const ValueKey<String>('sites_hint_add_booking'),
        message: SitesStrings.hintAddBooking.counted(doctors),
        icon: AppIcons.info,
        fg: c.info,
        bg: c.infoSoft,
      );
    }
    if (doctors == 0 && section) {
      return AppBanner(
        key: const ValueKey<String>('sites_hint_no_doctors'),
        message: SitesStrings.hintBookingNoDoctors.tr(),
        icon: AppIcons.info,
        fg: c.info,
        bg: c.infoSoft,
        action: AppButton(
          key: const ValueKey<String>('sites_hint_open_booking'),
          label: SitesStrings.hintOpenBooking.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => context.go(AppRoutes.settingsBooking),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// What is left of the editor's AI writing help (`sites-ai` `quota`); nothing until it is read.
class SiteAiQuotaLine extends StatelessWidget {
  const SiteAiQuotaLine({required this.quota, super.key});

  final SiteAiQuota? quota;

  @override
  Widget build(BuildContext context) {
    final SiteAiQuota? q = quota;
    if (q == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.s4),
      child: Text(
        SitesStrings.aiQuotaLine.tr(args: <String>['${q.left}', '${q.monthUsed}', '${q.monthMax}']),
        key: const ValueKey<String>('sites_ai_quota'),
        style: context.type.caption.copyWith(color: context.colors.textMuted),
      ),
    );
  }
}
