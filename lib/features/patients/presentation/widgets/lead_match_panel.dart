import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_value_text.dart';
import 'package:synapse/features/patients/domain/entities/lead_match.dart';

/// Same phone as a lead (specs/016 "Register patient sheet"): an information banner; the link
/// happens on save, no action needed.
class LeadLinkBanner extends StatelessWidget {
  const LeadLinkBanner({required this.lead, super.key});

  final LeadMatch lead;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = Localizations.localeOf(context).languageCode;
    final DateTime? at = lead.wroteAt;
    return AppBanner(
      key: const ValueKey<String>('register_lead_banner'),
      message: InboxStrings.registerLeadMatch.tr(
        args: <String>[at == null ? '' : AppFormat.date(at.toLocal(), lang)],
      ),
      icon: AppIcons.chat,
      fg: c.info,
      bg: c.infoSoft,
    );
  }
}

/// No phone match, similar names: "Is this the same person?" with up to three people who wrote in
/// the last 30 days, each with **Yes, link**, and **No, someone else** below.
class SimilarLeadsPanel extends StatelessWidget {
  const SimilarLeadsPanel({
    required this.candidates,
    required this.onLink,
    required this.onNo,
    this.isSaving = false,
    super.key,
  });

  final List<LeadMatch> candidates;
  final ValueChanged<LeadMatch> onLink;
  final VoidCallback onNo;
  final bool isSaving;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = Localizations.localeOf(context).languageCode;
    return Container(
      key: const ValueKey<String>('similar_leads_panel'),
      padding: const EdgeInsets.all(AppSizes.s16),
      decoration: BoxDecoration(
        color: c.infoSoft,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Icon(AppIcons.chat, size: 20, color: c.info),
              const SizedBox(width: AppSizes.s8),
              Expanded(
                child: Text(
                  InboxStrings.registerSamePerson.tr(),
                  style: t.bodyStrong.copyWith(color: c.textPrimary),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSizes.s4),
          Text(
            InboxStrings.registerSamePersonBody.tr(),
            style: t.caption.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: AppSizes.s12),
          for (final LeadMatch l in candidates)
            Padding(
              padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s8),
              child: Container(
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(AppSizes.rMd),
                  border: Border.all(color: c.border),
                ),
                child: AppListTile(
                  leading: AppAvatar(name: l.name),
                  title: l.name,
                  subtitle: Wrap(
                    spacing: AppSizes.s8,
                    children: <Widget>[
                      if (l.phone.isNotEmpty)
                        AppPhoneText(l.phone, style: t.caption.copyWith(color: c.textMuted)),
                      if (l.wroteAt != null)
                        Text(
                          InboxStrings.registerWroteOn.tr(
                            args: <String>[AppFormat.date(l.wroteAt!.toLocal(), lang)],
                          ),
                          style: t.caption.copyWith(color: c.textMuted),
                        ),
                    ],
                  ),
                  trailing: AppButton(
                    key: ValueKey<String>('link_lead_${l.id}'),
                    label: InboxStrings.registerYesLink.tr(),
                    variant: AppButtonVariant.secondary,
                    onPressed: isSaving ? null : () => onLink(l),
                  ),
                ),
              ),
            ),
          const SizedBox(height: AppSizes.s4),
          AppButton(
            key: const ValueKey<String>('link_lead_no'),
            label: InboxStrings.registerNotSame.tr(),
            variant: AppButtonVariant.ghost,
            expand: true,
            isLoading: isSaving,
            onPressed: onNo,
          ),
        ],
      ),
    );
  }
}
