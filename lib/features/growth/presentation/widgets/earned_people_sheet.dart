import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/features/growth/domain/entities/earned_row.dart';
import 'package:synapse/features/growth/domain/entities/earned_summary.dart';
import 'package:synapse/features/growth/presentation/widgets/growth_format.dart';

/// The people behind a month of "Synapse earned you" (FR-016, `AppSideSheet` 560): name, part, source (ad or flow),
/// counted payments and refunds with their dates and the "also" reasons; each opens the person's profile. 50 a page.
class EarnedPeopleSheet extends StatefulWidget {
  const EarnedPeopleSheet({
    required this.title,
    required this.people,
    required this.currency,
    required this.onOpenPerson,
    super.key,
  });

  final String title;
  final Future<Either<Failure, List<EarnedPerson>>> people;
  final String currency;
  final ValueChanged<String> onOpenPerson;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required Future<Either<Failure, List<EarnedPerson>>> people,
    required String currency,
    required ValueChanged<String> onOpenPerson,
  }) => showAppSideSheet<void>(
    context,
    width: AppSizes.sheetMedium,
    builder: (_) => EarnedPeopleSheet(
      title: title,
      people: people,
      currency: currency,
      onOpenPerson: onOpenPerson,
    ),
  );

  @override
  State<EarnedPeopleSheet> createState() => _EarnedPeopleSheetState();
}

class _EarnedPeopleSheetState extends State<EarnedPeopleSheet> {
  static const int _page = 50;
  int _shown = _page;

  static String _part(EarnedPart p) => switch (p) {
    EarnedPart.ads => GrowthStrings.partAds,
    EarnedPart.flowsNew => GrowthStrings.partFlows,
    EarnedPart.broughtBack => GrowthStrings.partBack,
  }.tr();

  static String _kind(String k) => switch (k) {
    'deposit' => BillingStrings.kindDeposit,
    'refund' => BillingStrings.kindRefund,
    _ => BillingStrings.kindPayment,
  }.tr();

  @override
  Widget build(BuildContext context) {
    return AppSideSheet(
      key: const ValueKey<String>('growth_earned_people'),
      title: widget.title,
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      child: FutureBuilder<Either<Failure, List<EarnedPerson>>>(
        future: widget.people,
        builder: (BuildContext context, AsyncSnapshot<Either<Failure, List<EarnedPerson>>> s) {
          final Either<Failure, List<EarnedPerson>>? r = s.data;
          if (r == null) {
            return const AppSkeleton(rows: 4);
          }
          return r.fold(
            (Failure f) => AppEmptyState(
              icon: f is NeedsInternetFailure ? AppIcons.syncOffline : AppIcons.info,
              title: f is NeedsInternetFailure
                  ? GrowthStrings.dashNeedsInternet.tr()
                  : GrowthStrings.errorTitle.tr(),
            ),
            (List<EarnedPerson> people) => _list(context, people),
          );
        },
      ),
    );
  }

  Widget _list(BuildContext context, List<EarnedPerson> people) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final String lang = context.locale.languageCode;
    if (people.isEmpty) {
      return AppEmptyState(icon: AppIcons.info, title: GrowthStrings.earnedNobody.tr());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(GrowthStrings.cardPeople.counted(people.length), style: t.bodyStrong),
        for (final EarnedPerson p in people.take(_shown))
          AppListTile(
            key: ValueKey<String>('growth_earned_person_${p.contactId}'),
            title: p.code == null ? p.name : '${p.name} · ${p.code}',
            trailing: Text(
              GrowthFormat.money(p.totalMinor, widget.currency),
              textDirection: TextDirection.ltr,
              style: t.bodyStrong,
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSizes.s2,
              children: <Widget>[
                Text(
                  p.parts.keys.map(_part).join(' · '),
                  style: t.caption.copyWith(color: c.textSecondary),
                ),
                for (final EarnedRow r in p.rows)
                  Text(
                    <String>[
                      '${AppFormat.date(r.paidAt.toLocal(), lang)} · ${_kind(r.kind)} '
                          '${GrowthFormat.money(r.amountMinor, widget.currency)}',
                      if (r.source != null)
                        '${GrowthStrings.earnedSource.tr()}: ${r.source!.name(lang)}',
                      if (r.also.isNotEmpty)
                        GrowthStrings.earnedAlso.tr(
                          args: <String>[
                            r.also
                                .map((EarnedSource a) => a.name(lang))
                                .join(lang == 'ar' ? '، ' : ', '),
                          ],
                        ),
                    ].join(' · '),
                    style: t.caption.copyWith(color: c.textSecondary),
                  ),
              ],
            ),
            onPressed: () => widget.onOpenPerson(p.contactId),
          ),
        if (people.length > _shown)
          AppButton(
            key: const ValueKey<String>('growth_earned_people_more'),
            label: GrowthStrings.earnedMore.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => setState(() => _shown += _page),
          ),
      ],
    );
  }
}
