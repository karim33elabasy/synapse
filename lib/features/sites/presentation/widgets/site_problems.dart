import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/sites_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/features/sites/domain/failures/sites_failures.dart';

/// Where a problem is, in words: `pages[1].draft.sections[0].content.title.ar` reads
/// "Page 2 · Section 1 · title · ar". The names of the fields stay as the Worker gives them.
String describeProblemPath(String path) {
  final List<String> parts = <String>[];
  for (final String seg in path.split('.')) {
    final RegExpMatch? m = RegExp(r'^([A-Za-z_]+)((?:\[\d+\])*)$').firstMatch(seg);
    if (m == null) {
      parts.add(seg);
      continue;
    }
    final String name = m.group(1)!;
    final List<int> at = <int>[
      for (final RegExpMatch i in RegExp(r'\[(\d+)\]').allMatches(m.group(2)!))
        int.parse(i.group(1)!),
    ];
    if (name == 'pages' && at.isNotEmpty) {
      parts.add(SitesStrings.problemPage.tr(args: <String>['${at.first + 1}']));
    } else if (name == 'sections' && at.isNotEmpty) {
      parts.add(SitesStrings.problemSection.tr(args: <String>['${at.first + 1}']));
    } else if (name == 'extra_langs' && at.isNotEmpty) {
      parts.add(SitesStrings.problemLanguage.tr(args: <String>['${at.first + 1}']));
    } else {
      final String? key = switch (name) {
        'site' => SitesStrings.problemSite,
        'theme' => SitesStrings.problemTheme,
        'settings' => SitesStrings.problemSettings,
        'pages' => SitesStrings.problemPages,
        _ => null,
      };
      if (name == 'draft' || name == 'content') {
        continue;
      }
      parts.add(key == null ? seg : key.tr());
    }
  }
  return parts.join(' · ');
}

/// Why, in plain words; a code this app does not know is shown as it is.
String describeProblemCode(String code) {
  final String? key = SitesStrings.problemKey(code);
  return key == null ? SitesStrings.problemUnknown.tr(args: <String>[code]) : key.tr();
}

/// "Page «about» · Section 3 · Testimonial number 2": where a testimonial or before / after pair lacks its consent.
/// A position the Worker counts from 0 is shown from 1; a slug or a name is shown as it is.
String describeConsentGap(ConsentGap g) {
  String position(String v) {
    final int? n = int.tryParse(v);
    return n == null ? v : '${n + 1}';
  }

  final String? kind = switch (g.type) {
    'testimonials' || 'testimonial' => SitesStrings.consentTestimonial,
    'before_after' => SitesStrings.consentBeforeAfter,
    _ => null,
  };
  final String? item = g.item;
  return <String>[
    if (g.page != null && g.page!.isNotEmpty) SitesStrings.consentPage.tr(args: <String>[g.page!]),
    if (g.section != null && g.section!.isNotEmpty)
      SitesStrings.problemSection.tr(args: <String>[position(g.section!)]),
    <String>[
      kind == null ? g.type : kind.tr(),
      if (item != null && item.isNotEmpty)
        SitesStrings.consentItem.tr(args: <String>[position(item)]),
    ].join(' '),
  ].join(' · ');
}

/// What the Worker said about a refusal, under the banner: its sentence, then each problem with
/// where it is and why. Nothing when the refusal carries neither.
class SiteProblems extends StatelessWidget {
  const SiteProblems({required this.failure, super.key});

  final SitesFailure failure;

  /// How many problems are listed before "and N more".
  static const int shown = 8;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<SiteProblem> errors = failure.errors;
    final String? detail = failure.detail;
    final List<ConsentGap> consent = failure.consent;
    if (errors.isEmpty && detail == null && consent.isEmpty) {
      return const SizedBox.shrink();
    }
    final int extra = errors.length - shown;
    final int consentExtra = consent.length - shown;
    return AppCard(
      key: const ValueKey<String>('sites_problems'),
      padding: const EdgeInsets.all(AppSizes.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (detail != null)
            Text(
              detail,
              key: const ValueKey<String>('sites_problem_detail'),
              style: context.type.body.copyWith(color: c.textPrimary),
            ),
          if (consent.isNotEmpty) ...<Widget>[
            Text(
              SitesStrings.consentTitle.tr(),
              style: context.type.label.copyWith(color: c.textSecondary),
            ),
            for (final ConsentGap g in consent.take(shown))
              Column(
                key: const ValueKey<String>('sites_consent_gap'),
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    describeConsentGap(g),
                    style: context.type.body.copyWith(color: c.textPrimary),
                  ),
                  Text(
                    (g.code == 'consent_unknown'
                            ? SitesStrings.consentGapUnknown
                            : SitesStrings.consentGapMissing)
                        .tr(),
                    style: context.type.caption.copyWith(color: c.textMuted),
                  ),
                ],
              ),
            if (consentExtra > 0)
              Text(
                SitesStrings.problemsMore.tr(args: <String>['$consentExtra']),
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            Text(
              SitesStrings.consentFix.tr(),
              key: const ValueKey<String>('sites_consent_fix'),
              style: context.type.bodyStrong.copyWith(color: c.textPrimary),
            ),
          ],
          if (errors.isNotEmpty)
            Text(
              SitesStrings.problemsTitle.tr(),
              style: context.type.label.copyWith(color: c.textSecondary),
            ),
          for (final SiteProblem p in errors.take(shown))
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  describeProblemPath(p.path),
                  style: context.type.body.copyWith(color: c.textPrimary),
                ),
                Text(
                  describeProblemCode(p.code),
                  style: context.type.caption.copyWith(color: c.textMuted),
                ),
              ],
            ),
          if (extra > 0)
            Text(
              SitesStrings.problemsMore.tr(args: <String>['$extra']),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
        ],
      ),
    );
  }
}
