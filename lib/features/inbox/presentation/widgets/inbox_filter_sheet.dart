import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/inbox_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_temperature_chip.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_codes.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_filter.dart';
import 'package:synapse/features/inbox/presentation/widgets/channel_chip.dart';
import 'package:synapse/features/inbox/presentation/widgets/inbox_labels.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';

/// The filter sheet (`AppSideSheet` 480): temperature, tags, where they came from, WhatsApp on the
/// number, and "has no person yet". Returns the new filter, or null when closed.
Future<InboxFilter?> showInboxFilterSheet(
  BuildContext context, {
  required InboxFilter filter,
  required List<TagEntity> tags,
}) {
  return showAppSideSheet<InboxFilter>(
    context,
    builder: (BuildContext sheet) => _FilterSheet(initial: filter, tags: tags),
  );
}

class _FilterSheet extends StatefulWidget {
  const _FilterSheet({required this.initial, required this.tags});

  final InboxFilter initial;
  final List<TagEntity> tags;

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late InboxFilter _f = widget.initial;

  Set<T> _toggle<T>(Set<T> s, T v) => s.contains(v) ? (<T>{...s}..remove(v)) : <T>{...s, v};

  @override
  Widget build(BuildContext context) {
    final String lang = Localizations.localeOf(context).languageCode;
    // Stored clinic and Synapse tags: the Inbox filter reads `contact_tags`.
    final List<TagEntity> tags = widget.tags.where((TagEntity t) => !t.isAutomatic).toList();
    return AppSideSheet(
      title: InboxStrings.filtersTitle.tr(),
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.end,
        spacing: AppSizes.s8,
        children: <Widget>[
          AppButton(
            label: InboxStrings.filtersClear.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: _f.activeCount == 0 ? null : () => setState(() => _f = _f.cleared()),
          ),
          AppButton(
            key: const ValueKey<String>('inbox_filters_show'),
            label: InboxStrings.filtersShow.tr(),
            onPressed: () => Navigator.of(context).pop(_f),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s24,
        children: <Widget>[
          _Group(
            title: InboxStrings.filtersPeople.tr(),
            children: <Widget>[
              for (final (InboxPeople, String) p in <(InboxPeople, String)>[
                (InboxPeople.leads, InboxStrings.filtersPeopleLeads.tr()),
                (InboxPeople.patients, InboxStrings.filtersPeoplePatients.tr()),
              ])
                AppChip(
                  key: ValueKey<String>('inbox_people_${p.$1.name}'),
                  label: p.$2,
                  selected: _f.people == p.$1,
                  onPressed: () => setState(
                    () => _f = _f.copyWith(people: _f.people == p.$1 ? InboxPeople.all : p.$1),
                  ),
                ),
            ],
          ),
          _Group(
            title: InboxStrings.termsTemperature.tr(),
            children: <Widget>[
              for (final InboxTemperature t in InboxTemperature.values)
                AppChip(
                  label: InboxLabels.temperature(t)!.word,
                  icon: InboxLabels.temperature(t)!.icon,
                  selected: _f.temperatures.contains(t),
                  onPressed: () =>
                      setState(() => _f = _f.copyWith(temperatures: _toggle(_f.temperatures, t))),
                ),
            ],
          ),
          if (tags.isNotEmpty)
            _Group(
              title: TagStrings.title.tr(),
              children: <Widget>[
                for (final TagEntity t in tags)
                  AppChip(
                    label: t.nameIn(lang),
                    dot: t.colorIndex == null ? null : context.colors.tag(t.colorIndex!).fg,
                    selected: _f.tagIds.contains(t.id),
                    onPressed: () =>
                        setState(() => _f = _f.copyWith(tagIds: _toggle(_f.tagIds, t.id))),
                  ),
              ],
            ),
          _Group(
            title: InboxStrings.filtersSource.tr(),
            children: <Widget>[
              for (final (InboxSource, String) s in <(InboxSource, String)>[
                (InboxSource.ad, InboxStrings.filtersSourceAd.tr()),
                (InboxSource.direct, InboxStrings.personCameDirect.tr()),
              ])
                AppChip(
                  label: s.$2,
                  selected: _f.source == s.$1,
                  onPressed: () => setState(
                    () => _f = _f.copyWith(source: _f.source == s.$1 ? InboxSource.any : s.$1),
                  ),
                ),
            ],
          ),
          _Group(
            title: InboxStrings.filtersWhatsapp.tr(),
            children: <Widget>[
              for (final WaState w in WaState.values)
                AppChip(
                  label: InboxLabels.waState(w),
                  selected: _f.waStates.contains(w),
                  onPressed: () =>
                      setState(() => _f = _f.copyWith(waStates: _toggle(_f.waStates, w))),
                ),
            ],
          ),
          _Group(
            title: InboxStrings.filtersChannel.tr(),
            children: <Widget>[
              for (final InboxChannel ch in InboxChannel.values)
                AppChip(
                  key: ValueKey<String>('inbox_channel_${ch.value}'),
                  label: ChannelChip.label(ch) ?? 'WhatsApp',
                  selected: _f.channels.contains(ch),
                  onPressed: () =>
                      setState(() => _f = _f.copyWith(channels: _toggle(_f.channels, ch))),
                ),
            ],
          ),
          AppCheckbox(
            key: const ValueKey<String>('inbox_unread_only'),
            value: _f.unreadOnly,
            label: InboxStrings.filtersUnread.tr(),
            onChanged: (bool v) => setState(() => _f = _f.copyWith(unreadOnly: v)),
          ),
          AppCheckbox(
            value: _f.noPersonOnly,
            label: InboxStrings.filtersNoPerson.tr(),
            onChanged: (bool v) => setState(() => _f = _f.copyWith(noPersonOnly: v)),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s8,
      children: <Widget>[
        Text(title, style: context.type.label.copyWith(color: context.colors.textSecondary)),
        Wrap(spacing: AppSizes.s8, runSpacing: AppSizes.s8, children: children),
      ],
    );
  }
}
