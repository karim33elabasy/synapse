import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/tag_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// Where a tag comes from; the picker lists the groups in this order.
enum AppTagGroup { recent, clinic, synapse, system }

/// One tag the picker can offer. Plain values: the screen maps its own tag entity to this.
@immutable
class AppTagOption {
  const AppTagOption({
    required this.id,
    required this.label,
    this.otherLabel,
    this.group = AppTagGroup.clinic,
    this.specialty,
    this.colorIndex,
    this.peopleCount,
    this.temporaryDays,
    this.automatic = false,
  });

  final String id;

  /// The name in the app's language.
  final String label;

  /// The name in the other language; search matches both.
  final String? otherLabel;
  final AppTagGroup group;

  /// The clinic department it belongs to (already worded); tags are grouped by it.
  final String? specialty;

  /// Index into the eight tag hues; null for system tags.
  final int? colorIndex;
  final int? peopleCount;

  /// Set for a temporary tag: how many days it lasts by default.
  final int? temporaryDays;

  /// Added by the system; shown muted and cannot be picked.
  final bool automatic;

  bool matches(String q) {
    if (q.isEmpty) {
      return true;
    }
    final String n = q.toLowerCase();
    return label.toLowerCase().contains(n) || (otherLabel?.toLowerCase().contains(n) ?? false);
  }
}

/// The tag picker (specs/016 Settings › Tags): type to search in both languages, grouped
/// (recently used, clinic's tags by specialty, Synapse tags, then system tags), Enter adds the
/// highlighted tag. When [onCreate] is given and nothing matches exactly, a "Create" row adds
/// a new tag. A temporary tag shows its days; the screen asks for the days after [onPick].
class AppTagPicker extends StatefulWidget {
  const AppTagPicker({
    required this.options,
    required this.onPick,
    this.onCreate,
    this.initialQuery = '',
    this.autofocus = true,
    super.key,
  });

  final List<AppTagOption> options;
  final ValueChanged<AppTagOption> onPick;

  /// Null when this member may not create tags.
  final ValueChanged<String>? onCreate;
  final String initialQuery;
  final bool autofocus;

  @override
  State<AppTagPicker> createState() => _AppTagPickerState();
}

/// A row of the list: a group heading, a tag, or the "Create" row.
sealed class _Row {
  const _Row();
}

class _Heading extends _Row {
  const _Heading(this.text);
  final String text;
}

class _Option extends _Row {
  const _Option(this.option);
  final AppTagOption option;
}

class _Create extends _Row {
  const _Create(this.query);
  final String query;
}

class _AppTagPickerState extends State<AppTagPicker> {
  late final TextEditingController _query = TextEditingController(text: widget.initialQuery);
  int _highlight = 0;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  String _groupName(AppTagGroup g) => switch (g) {
    AppTagGroup.recent => TagStrings.pickerGroupRecent.tr(),
    AppTagGroup.clinic => TagStrings.pickerGroupClinic.tr(),
    AppTagGroup.synapse => TagStrings.pickerGroupSynapse.tr(),
    AppTagGroup.system => TagStrings.pickerGroupSystem.tr(),
  };

  List<_Row> _rows() {
    final String q = _query.text.trim();
    final List<_Row> rows = <_Row>[];
    for (final AppTagGroup g in AppTagGroup.values) {
      final List<AppTagOption> inGroup = widget.options
          .where((AppTagOption o) => o.group == g && o.matches(q))
          .toList();
      final List<String?> specialties = <String?>[
        null,
        ...inGroup.map((AppTagOption o) => o.specialty).whereType<String>().toSet(),
      ];
      for (final String? sp in specialties) {
        final List<AppTagOption> these = inGroup
            .where((AppTagOption o) => o.specialty == sp)
            .toList();
        if (these.isEmpty) {
          continue;
        }
        rows.add(_Heading(sp == null ? _groupName(g) : '${_groupName(g)} · $sp'));
        rows.addAll(these.map(_Option.new));
      }
    }
    final bool exact = widget.options.any(
      (AppTagOption o) =>
          o.label.toLowerCase() == q.toLowerCase() ||
          o.otherLabel?.toLowerCase() == q.toLowerCase(),
    );
    if (widget.onCreate != null && q.isNotEmpty && !exact) {
      rows.add(_Create(q));
    }
    return rows;
  }

  /// Rows Enter can act on: tags that are not automatic, and the "Create" row.
  List<_Row> _actionable(List<_Row> rows) =>
      rows.where((_Row r) => (r is _Option && !r.option.automatic) || r is _Create).toList();

  void _activate(_Row row) {
    switch (row) {
      case _Option(:final AppTagOption option):
        if (!option.automatic) {
          widget.onPick(option);
        }
      case _Create(:final String query):
        widget.onCreate?.call(query);
      case _Heading():
        break;
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    final List<_Row> act = _actionable(_rows());
    if (act.isEmpty) {
      return KeyEventResult.ignored;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
      setState(() => _highlight = (_highlight + 1) % act.length);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
      setState(() => _highlight = (_highlight - 1 + act.length) % act.length);
      return KeyEventResult.handled;
    }
    if (e.logicalKey == LogicalKeyboardKey.enter) {
      _activate(act[_highlight.clamp(0, act.length - 1)]);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final List<_Row> rows = _rows();
    final List<_Row> act = _actionable(rows);
    final _Row? highlighted = act.isEmpty ? null : act[_highlight.clamp(0, act.length - 1)];
    final String q = _query.text.trim();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSizes.tagPickerWidth),
      child: AppGlass(
        kind: GlassKind.overlay,
        radius: BorderRadius.circular(AppSizes.rLg),
        shadowLevel: 2,
        // A searchable list: solid, whatever the level (FR-014).
        solid: true,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppSizes.rLg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Focus(
                onKeyEvent: _onKey,
                skipTraversal: true,
                child: Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: AppSizes.s12,
                    vertical: AppSizes.s8 + AppSizes.s2,
                  ),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: c.border)),
                  ),
                  child: AppTextField(
                    controller: _query,
                    kind: AppTextFieldKind.search,
                    prefixIcon: AppIcons.search,
                    placeholder: TagStrings.pickerSearch.tr(),
                    autofocus: widget.autofocus,
                    onChanged: (_) => setState(() => _highlight = 0),
                  ),
                ),
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: AppSizes.tagPickerListMax),
                  child: rows.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(AppSizes.s16),
                          child: Text(
                            TagStrings.pickerEmpty.tr(args: <String>[q]),
                            style: t.body.copyWith(color: c.textMuted),
                          ),
                        )
                      : ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4),
                          children: <Widget>[
                            for (final _Row r in rows) _row(context, r, identical(r, highlighted)),
                          ],
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, _Row r, bool highlighted) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    switch (r) {
      case _Heading(:final String text):
        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            AppSizes.s12,
            AppSizes.s8,
            AppSizes.s12,
            AppSizes.s4,
          ),
          child: Semantics(
            header: true,
            child: Text(
              text,
              style: t.caption.copyWith(color: c.textMuted, fontWeight: FontWeight.w600),
            ),
          ),
        );
      case _Create(:final String query):
        return _line(
          context,
          highlighted: highlighted,
          onPressed: () => _activate(r),
          leading: Icon(AppIcons.add, size: AppSizes.chipIcon, color: c.primary),
          label: TagStrings.pickerCreate.tr(args: <String>[query]),
          labelColor: c.primary,
        );
      case _Option(:final AppTagOption option):
        final int? index = option.colorIndex;
        final int? days = option.temporaryDays;
        final int? count = option.peopleCount;
        return _line(
          context,
          highlighted: highlighted,
          onPressed: option.automatic ? null : () => _activate(r),
          leading: Container(
            width: AppSizes.s8 + AppSizes.s2,
            height: AppSizes.s8 + AppSizes.s2,
            decoration: BoxDecoration(
              color: index == null ? c.borderControl : c.tag(index).fg,
              shape: BoxShape.circle,
            ),
          ),
          label: option.label,
          labelColor: option.automatic ? c.textMuted : c.textPrimary,
          detail: days == null ? null : TagStrings.kindTemporaryDays.counted(days),
          trailing: option.automatic
              ? TagStrings.kindComputed.tr()
              : (count == null ? null : TagStrings.peopleCount.counted(count)),
        );
    }
  }

  Widget _line(
    BuildContext context, {
    required bool highlighted,
    required VoidCallback? onPressed,
    required Widget leading,
    required String label,
    required Color labelColor,
    String? detail,
    String? trailing,
  }) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final TextStyle small = t.caption.copyWith(color: c.textMuted);
    return AppPressable(
      onPressed: onPressed,
      radius: 0,
      showFocusRing: false,
      semanticLabel: <String?>[label, detail, trailing].whereType<String>().join(', '),
      builder: (BuildContext context, PressState s) => Container(
        color: highlighted
            ? c.primarySoft
            : (s.hovered && s.enabled ? c.surfaceSunken : AppColors.transparent),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s12,
          vertical: AppSizes.s8,
        ),
        child: Row(
          spacing: AppSizes.s8 + AppSizes.s2,
          children: <Widget>[
            leading,
            Expanded(
              child: Text.rich(
                TextSpan(
                  text: label,
                  children: <InlineSpan>[
                    if (detail != null) TextSpan(text: '  ·  $detail', style: small),
                  ],
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.label.copyWith(color: labelColor, fontWeight: FontWeight.w400),
              ),
            ),
            if (trailing != null) Text(trailing, style: small),
          ],
        ),
      ),
    );
  }
}
