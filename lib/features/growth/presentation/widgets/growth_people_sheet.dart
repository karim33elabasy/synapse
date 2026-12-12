import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/growth_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_list_tile.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_states.dart';

typedef GrowthPerson = ({String id, String? code, String name});

/// The people behind a tile or a loss reason (FR-019, FR-023; `AppSideSheet` 560): name and code, 50 a page; each
/// opens the person's profile. Its count equals the figure it was opened from.
class GrowthPeopleSheet extends StatefulWidget {
  const GrowthPeopleSheet({
    required this.title,
    required this.people,
    required this.onOpenPerson,
    super.key,
  });

  final String title;

  /// Null when the figure came from the server (its list is not on this PC).
  final Future<Either<Failure, List<GrowthPerson>>>? people;
  final ValueChanged<String> onOpenPerson;

  static Future<void> show(
    BuildContext context, {
    required String title,
    required Future<Either<Failure, List<GrowthPerson>>>? people,
    required ValueChanged<String> onOpenPerson,
  }) => showAppSideSheet<void>(
    context,
    width: AppSizes.sheetMedium,
    builder: (_) => GrowthPeopleSheet(title: title, people: people, onOpenPerson: onOpenPerson),
  );

  @override
  State<GrowthPeopleSheet> createState() => _GrowthPeopleSheetState();
}

class _GrowthPeopleSheetState extends State<GrowthPeopleSheet> {
  static const int _page = 50;
  int _shown = _page;

  @override
  Widget build(BuildContext context) {
    final Future<Either<Failure, List<GrowthPerson>>>? people = widget.people;
    return AppSideSheet(
      key: const ValueKey<String>('growth_people_sheet'),
      title: GrowthStrings.peopleTitle.tr(args: <String>[widget.title]),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      child: people == null
          ? AppEmptyState(icon: AppIcons.syncOffline, title: GrowthStrings.peopleFromServer.tr())
          : FutureBuilder<Either<Failure, List<GrowthPerson>>>(
              future: people,
              builder:
                  (BuildContext context, AsyncSnapshot<Either<Failure, List<GrowthPerson>>> s) {
                    final Either<Failure, List<GrowthPerson>>? r = s.data;
                    if (r == null) {
                      return const AppSkeleton(rows: 4);
                    }
                    return r.fold(
                      (_) =>
                          AppEmptyState(icon: AppIcons.info, title: GrowthStrings.errorTitle.tr()),
                      (List<GrowthPerson> list) => _list(context, list),
                    );
                  },
            ),
    );
  }

  Widget _list(BuildContext context, List<GrowthPerson> people) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    if (people.isEmpty) {
      return AppEmptyState(icon: AppIcons.info, title: GrowthStrings.peopleNone.tr());
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(GrowthStrings.peopleHelp.tr(), style: t.caption.copyWith(color: c.textSecondary)),
        Text(GrowthStrings.cardPeople.counted(people.length), style: t.bodyStrong),
        for (final GrowthPerson p in people.take(_shown))
          AppListTile(
            key: ValueKey<String>('growth_person_${p.id}'),
            title: p.code == null ? p.name : '${p.name} · ${p.code}',
            onPressed: () => widget.onOpenPerson(p.id),
          ),
        if (people.length > _shown)
          AppButton(
            key: const ValueKey<String>('growth_people_more'),
            label: GrowthStrings.earnedMore.tr(),
            variant: AppButtonVariant.secondary,
            onPressed: () => setState(() => _shown += _page),
          ),
      ],
    );
  }
}
