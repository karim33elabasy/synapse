import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_select.dart';
import 'package:synapse/core/widgets/app_side_sheet.dart';
import 'package:synapse/core/widgets/app_tag_chip.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/tags/domain/entities/tag.dart';
import 'package:synapse/features/tags/domain/params/tag_params.dart';
import 'package:synapse/features/tags/domain/rules/tag_rules.dart';
import 'package:synapse/features/tags/presentation/manager/tags_settings_cubit.dart';
import 'package:synapse/features/tags/presentation/widgets/tag_labels.dart';

/// The add / edit sheet of Settings › Tags (`AppSideSheet` 480). A system or computed tag, or any
/// tag for a member without `tags.manage`, opens read-only with "What adds it".
class TagSheet extends StatefulWidget {
  const TagSheet({required this.tag, super.key});

  /// Null adds a new tag.
  final TagEntity? tag;

  @override
  State<TagSheet> createState() => _TagSheetState();
}

class _TagSheetState extends State<TagSheet> {
  late final TagEntity? _t = widget.tag;
  late final TextEditingController _nameEn = TextEditingController(text: _t?.nameEn ?? '');
  late final TextEditingController _nameAr = TextEditingController(text: _t?.nameAr ?? '');
  late final TextEditingController _descEn = TextEditingController(text: _t?.descriptionEn ?? '');
  late final TextEditingController _descAr = TextEditingController(text: _t?.descriptionAr ?? '');
  late final TextEditingController _sub = TextEditingController(text: _t?.subSpecialty ?? '');
  late final TextEditingController _days = TextEditingController(text: '${_t?.defaultDays ?? 30}');
  late final TextEditingController _group = TextEditingController(text: _t?.exclusiveGroup ?? '');
  late int _colour = _t?.colorIndex ?? 0;
  late String _department = _t?.departmentId ?? '';
  late TagKind _kind = _t?.kind ?? TagKind.normal;
  bool _saving = false;
  String? _nameError;
  String? _daysError;

  static const List<TagKind> _kinds = <TagKind>[TagKind.normal, TagKind.temporary, TagKind.stage];

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _nameEn,
      _nameAr,
      _descEn,
      _descAr,
      _sub,
      _days,
      _group,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _readOnly {
    final TagEntity? t = _t;
    return (t != null && t.isAutomatic) || !context.read<TagsSettingsCubit>().canManage;
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _nameError = null;
      _daysError = null;
    });
    final TagsSettingsCubit cubit = context.read<TagsSettingsCubit>();
    final Failure? f = await cubit.save(
      SaveTagParams(
        id: _t?.id,
        nameEn: _nameEn.text,
        nameAr: _nameAr.text,
        descriptionEn: _descEn.text,
        descriptionAr: _descAr.text,
        colorIndex: _colour,
        departmentId: _department.isEmpty ? null : _department,
        subSpecialty: _sub.text,
        kind: _kind,
        days: int.tryParse(_days.text.trim()),
        exclusiveGroup: _group.text,
      ),
    );
    if (!mounted) {
      return;
    }
    if (f == null) {
      AppToast.show(context, message: TagStrings.formSaved.tr());
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _saving = false;
      if (f is ValidationFailure && f.field == TagFields.days) {
        _daysError = f.messageKey.tr(args: <String>['${TagRules.daysMax}']);
      } else if (f is ValidationFailure && f.field == TagFields.nameEn) {
        _nameError = f.messageKey.tr();
      }
    });
    if (f is! ValidationFailure) {
      AppToast.show(context, message: f.messageKey.tr(), tone: AppTone.danger);
    }
  }

  Future<void> _archive(TagEntity t, String label) async {
    final TagsSettingsCubit cubit = context.read<TagsSettingsCubit>();
    if (!t.isArchived) {
      final bool ok = await showAppConfirm(
        context,
        title: TagStrings.catalogueArchiveTitle.tr(args: <String>[label]),
        body: TagStrings.catalogueArchiveBody.tr(),
        confirmLabel: TagStrings.catalogueArchive.tr(),
        cancelLabel: CommonStrings.cancel.tr(),
        danger: true,
      );
      if (!ok || !mounted) {
        return;
      }
    }
    final Failure? f = await cubit.setArchived(t.id, archived: !t.isArchived);
    if (!mounted) {
      return;
    }
    AppToast.show(
      context,
      message: f != null
          ? f.messageKey.tr()
          : (t.isArchived ? TagStrings.catalogueRestored : TagStrings.catalogueArchived).tr(
              args: <String>[label],
            ),
      tone: f == null ? AppTone.success : AppTone.danger,
    );
    if (f == null) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final TagEntity? t = _t;
    final String title = t == null ? TagStrings.pickerTitle.tr() : TagLabels.name(t, lang);
    final bool readOnly = _readOnly;
    return AppSideSheet(
      title: title,
      closeTooltip: CommonStrings.close.tr(),
      onCloseRequested: () => Navigator.of(context).pop(),
      footer: readOnly
          ? Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                AppButton(
                  label: CommonStrings.close.tr(),
                  variant: AppButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            )
          : Row(
              spacing: AppSizes.s8,
              children: <Widget>[
                if (t != null)
                  AppButton(
                    key: const ValueKey<String>('tag_archive'),
                    label:
                        (t.isArchived ? TagStrings.catalogueRestore : TagStrings.catalogueArchive)
                            .tr(),
                    variant: t.isArchived ? AppButtonVariant.secondary : AppButtonVariant.danger,
                    onPressed: _saving ? null : () => _archive(t, title),
                  ),
                const Spacer(),
                AppButton(
                  label: CommonStrings.cancel.tr(),
                  variant: AppButtonVariant.ghost,
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                ),
                AppButton(
                  key: const ValueKey<String>('tag_save'),
                  label: CommonStrings.save.tr(),
                  isLoading: _saving,
                  disabledReason: TagStrings.savingReason.tr(),
                  onPressed: _saving ? null : _save,
                ),
              ],
            ),
      child: readOnly && t != null ? _ReadOnly(tag: t) : _form(context, lang),
    );
  }

  Widget _form(BuildContext context, String lang) {
    final AppColors c = context.colors;
    final List<TagSpecialty> specialties = context.watch<TagsSettingsCubit>().state.specialties;
    final String preview = _nameEn.text.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s16,
      children: <Widget>[
        AppTextField(
          key: const ValueKey<String>('tag_name_en'),
          controller: _nameEn,
          label: TagStrings.formNameEn.tr(),
          description: TagStrings.formNameDesc.tr(),
          help: TagStrings.nameEnHelp.tr(),
          maxLength: TagRules.nameMax,
          errorText: _nameError,
          autofocus: _t == null,
          ltr: true,
          onChanged: (_) => setState(() {}),
        ),
        AppTextField(
          key: const ValueKey<String>('tag_name_ar'),
          controller: _nameAr,
          label: TagStrings.formNameAr.tr(),
          help: TagStrings.nameArHelp.tr(),
          maxLength: TagRules.nameMax,
        ),
        AppTextField(
          controller: _descEn,
          label: TagStrings.formDescEn.tr(),
          help: TagStrings.descEnHelp.tr(),
          kind: AppTextFieldKind.multiline,
          maxLength: TagRules.descriptionMax,
          ltr: true,
        ),
        AppTextField(
          controller: _descAr,
          label: TagStrings.formDescAr.tr(),
          help: TagStrings.descArHelp.tr(),
          kind: AppTextFieldKind.multiline,
          maxLength: TagRules.descriptionMax,
        ),
        AppTextField(
          key: const ValueKey<String>('tag_exclusive_group'),
          controller: _group,
          label: TagStrings.formGroup.tr(),
          description: TagStrings.formGroupDesc.tr(),
          maxLength: 40,
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSizes.s8,
          children: <Widget>[
            AppInfoLabel(
              label: TagStrings.catalogueColColor.tr(),
              description: TagStrings.formColorDesc.tr(),
            ),
            Wrap(
              spacing: AppSizes.s8,
              runSpacing: AppSizes.s8,
              children: <Widget>[
                for (int i = 0; i < TagRules.colours; i++)
                  AppChip(
                    key: ValueKey<String>('tag_colour_$i'),
                    label: TagStrings.formColorN.tr(args: <String>['${i + 1}']),
                    dot: c.tag(i).fg,
                    selected: _colour == i,
                    onPressed: () => setState(() => _colour = i),
                  ),
              ],
            ),
            if (preview.isNotEmpty) AppTagChip(label: preview, colorIndex: _colour),
          ],
        ),
        AppSelect<String>(
          key: const ValueKey<String>('tag_specialty'),
          label: TagStrings.catalogueColSpecialty.tr(),
          placeholder: TagStrings.formSpecialtyAny.tr(),
          items: <String>['', ...specialties.map((TagSpecialty s) => s.id)],
          labelOf: (String id) {
            for (final TagSpecialty s in specialties) {
              if (s.id == id) {
                return s.nameIn(lang);
              }
            }
            return TagStrings.formSpecialtyAny.tr();
          },
          value: _department,
          onChanged: (String v) => setState(() => _department = v),
        ),
        AppTextField(
          controller: _sub,
          label: TagStrings.formSubSpecialty.tr(),
          help: TagStrings.subSpecialtyHelp.tr(),
          maxLength: TagRules.subSpecialtyMax,
        ),
        AppSegmented<TagKind>(
          key: const ValueKey<String>('tag_kind'),
          label: TagStrings.catalogueColKind.tr(),
          description: TagStrings.formKindDesc.tr(),
          value: _kinds.contains(_kind) ? _kind : TagKind.normal,
          onChanged: (TagKind k) => setState(() => _kind = k),
          segments: <AppSegment<TagKind>>[
            AppSegment<TagKind>(value: TagKind.normal, label: TagStrings.kindNormal.tr()),
            AppSegment<TagKind>(value: TagKind.temporary, label: TagStrings.kindTemporary.tr()),
            AppSegment<TagKind>(value: TagKind.stage, label: TagStrings.kindStage.tr()),
          ],
        ),
        if (_kind == TagKind.temporary)
          AppTextField(
            key: const ValueKey<String>('tag_days'),
            controller: _days,
            label: TagStrings.formDays.tr(),
            description: TagStrings.formDaysDesc.tr(),
            help: TagStrings.daysHelp.tr(),
            kind: AppTextFieldKind.number,
            maxLength: 4,
            errorText: _daysError,
          ),
      ],
    );
  }
}

/// A system or computed tag: what it is and what adds it; nothing to change.
class _ReadOnly extends StatelessWidget {
  const _ReadOnly({required this.tag});

  final TagEntity tag;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final AppTypography t = context.type;
    final AppColors c = context.colors;
    final String? why = TagLabels.why(tag, lang);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSizes.s12,
      children: <Widget>[
        AppStatusChip(label: TagLabels.kind(tag), tone: AppTone.neutral),
        Text(TagStrings.catalogueReadOnly.tr(), style: t.body.copyWith(color: c.textSecondary)),
        if (why != null) ...<Widget>[
          Text(TagStrings.catalogueWhatAddsIt.tr(), style: t.bodyStrong),
          Text(why, style: t.body),
        ],
      ],
    );
  }
}
