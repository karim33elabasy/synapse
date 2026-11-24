import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_empty_state.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_table.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/presentation/manager/tags_settings_cubit.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_labels.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_sheet.dart';

/// Settings › Tags (specs/016 ui-contract, `tags.manage`): the clinic's catalogue in a table
/// (colour, names, specialty, kind, people, archived). A clinic tag opens the add/edit sheet;
/// system and computed tags open read-only with "What adds it".
class TagsSettingsScreen extends StatefulWidget {
  const TagsSettingsScreen({super.key});

  @override
  State<TagsSettingsScreen> createState() => _TagsSettingsScreenState();
}

class _TagsSettingsScreenState extends State<TagsSettingsScreen> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<TagEntity> _visible(List<TagEntity> tags, String lang) {
    final String q = SearchNormalizer.normalize(_search.text.trim());
    if (q.isEmpty) {
      return tags;
    }
    return <TagEntity>[
      for (final TagEntity t in tags)
        if (<String>[
          TagLabels.name(t, lang),
          t.nameEn,
          t.nameAr ?? '',
        ].any((String s) => SearchNormalizer.normalize(s).contains(q)))
          t,
    ];
  }

  Future<void> _open(BuildContext context, [TagEntity? tag]) {
    final TagsSettingsCubit cubit = context.read<TagsSettingsCubit>();
    return showAppSideSheet<void>(
      context,
      builder: (_) => BlocProvider<TagsSettingsCubit>.value(
        value: cubit,
        child: TagSheet(tag: tag),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    return BlocBuilder<TagsSettingsCubit, TagsSettingsState>(
      builder: (BuildContext context, TagsSettingsState s) {
        final TagsSettingsCubit cubit = context.read<TagsSettingsCubit>();
        final List<TagEntity> shown = _visible(s.tags, lang);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppPageHeader(
              leading: AppIconButton(
                key: const ValueKey<String>('back_to_settings'),
                icon: AppIcons.back(context),
                tooltip: CommonStrings.back.tr(),
                onPressed: () => context.go(AppRoutes.settings),
              ),
              title: TagStrings.title.tr(),
              help: TagStrings.titleHelp.tr(),
              primaryAction: cubit.canManage
                  ? AppButton(
                      key: const ValueKey<String>('tags_add'),
                      label: TagStrings.pickerTitle.tr(),
                      icon: AppIcons.add,
                      onPressed: () => _open(context),
                    )
                  : null,
            ),
            AppDescription(TagStrings.catalogueDesc.tr()),
            const SizedBox(height: AppSizes.s16),
            Row(
              children: <Widget>[
                Expanded(
                  child: AppTextField(
                    key: const ValueKey<String>('tags_search'),
                    controller: _search,
                    kind: AppTextFieldKind.search,
                    prefixIcon: AppIcons.search,
                    placeholder: TagStrings.catalogueSearch.tr(),
                    help: TagStrings.searchHelp.tr(),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(width: AppSizes.s16),
                AppCheckbox(
                  key: const ValueKey<String>('tags_show_archived'),
                  value: s.showArchived,
                  label: TagStrings.catalogueShowArchived.tr(),
                  onChanged: cubit.setShowArchived,
                ),
              ],
            ),
            const SizedBox(height: AppSizes.s16),
            Expanded(child: _body(context, s, shown, lang)),
          ],
        );
      },
    );
  }

  Widget _body(BuildContext context, TagsSettingsState s, List<TagEntity> shown, String lang) {
    if (s.failure != null && s.tags.isEmpty) {
      return AppEmptyState(icon: AppIcons.tag, title: TagStrings.catalogueError.tr());
    }
    if (!s.loaded) {
      return const Center(child: CircularProgressIndicator());
    }
    if (shown.isEmpty) {
      return AppEmptyState(
        icon: AppIcons.tag,
        title: _search.text.trim().isEmpty
            ? TagStrings.catalogueEmpty.tr()
            : TagStrings.catalogueEmptyFilter.tr(),
      );
    }
    return AppTable<TagEntity>(
      columns: _columns(context, lang),
      items: shown,
      idOf: (TagEntity t) => t.id,
      onOpen: (TagEntity t) => _open(context, t),
    );
  }

  static String _orDash(String s) => s.isEmpty ? AppFormat.emptyValue : s;

  List<AppTableColumn<TagEntity>> _columns(BuildContext context, String lang) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    return <AppTableColumn<TagEntity>>[
      AppTableColumn<TagEntity>(
        label: TagStrings.catalogueColColor.tr(),
        cell: (BuildContext _, TagEntity g) {
          final int? i = g.isAutomatic ? null : g.colorIndex;
          return Align(
            alignment: AlignmentDirectional.centerStart,
            child: Container(
              width: AppSizes.s12,
              height: AppSizes.s12,
              decoration: BoxDecoration(
                color: i == null ? c.borderControl : c.tag(i).fg,
                shape: BoxShape.circle,
              ),
            ),
          );
        },
      ),
      AppTableColumn<TagEntity>(
        label: TagStrings.catalogueColName.tr(),
        flex: 4,
        cell: (BuildContext _, TagEntity g) {
          final String name = TagLabels.name(g, lang);
          final String other = g.isComputed ? '' : g.nameIn(lang == 'ar' ? 'en' : 'ar');
          return Text.rich(
            TextSpan(
              text: name,
              style: t.bodyStrong,
              children: <InlineSpan>[
                if (other.isNotEmpty && other != name)
                  TextSpan(
                    text: '  ·  $other',
                    style: t.caption.copyWith(color: c.textMuted),
                  ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          );
        },
      ),
      AppTableColumn<TagEntity>(
        label: TagStrings.catalogueColSpecialty.tr(),
        flex: 2,
        cell: (BuildContext _, TagEntity g) => Text(
          _orDash(<String?>[g.specialtyIn(lang), g.subSpecialty].whereType<String>().join(' · ')),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      AppTableColumn<TagEntity>(
        label: TagStrings.catalogueColKind.tr(),
        flex: 2,
        cell: (BuildContext _, TagEntity g) => Align(
          alignment: AlignmentDirectional.centerStart,
          child: AppStatusChip(
            label: TagLabels.kind(g),
            tone: g.isAutomatic ? AppTone.neutral : AppTone.info,
            icon: g.kind == TagKind.temporary ? AppIcons.temporary : null,
          ),
        ),
      ),
      AppTableColumn<TagEntity>(
        label: TagStrings.catalogueColPeople.tr(),
        endAligned: true,
        cell: (BuildContext _, TagEntity g) => Text(
          g.isComputed ? AppFormat.emptyValue : '${g.peopleCount}',
          style: t.numeric(t.body),
        ),
      ),
      AppTableColumn<TagEntity>(
        label: TagStrings.catalogueColArchived.tr(),
        flex: 2,
        cell: (BuildContext _, TagEntity g) => Text(
          g.archivedAt == null
              ? AppFormat.emptyValue
              : AppFormat.date(g.archivedAt!.toLocal(), lang),
        ),
      ),
    ];
  }
}
