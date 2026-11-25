import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/search_normalizer.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_description.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';
import 'package:synapse/core/widgets/app_pressable.dart';
import 'package:synapse/core/widgets/app_text_field.dart';

/// A choice from a list that can be typed to filter (names with Arabic letters match whatever
/// hamza or ya they were typed with). Up and Down move, Enter chooses, Escape closes. An optional
/// last row adds a new item.
class AppSelect<T> extends StatelessWidget {
  const AppSelect({
    required this.items,
    required this.labelOf,
    required this.value,
    required this.onChanged,
    required this.placeholder,
    this.onAddNew,
    this.addNewLabel,
    this.label,
    this.help,
    this.description,
    super.key,
  });

  final List<T> items;
  final String Function(T item) labelOf;
  final T? value;
  final ValueChanged<T> onChanged;
  final String placeholder;

  /// Called from the "add" row; when null the row is not shown.
  final VoidCallback? onAddNew;
  final String? addNewLabel;
  final String? label;

  /// The explanation behind the info icon. With it the label is shown above the field.
  final String? help;

  /// The always-visible line under the label: what the setting is used for.
  final String? description;

  @override
  Widget build(BuildContext context) {
    final String? help = this.help;
    final Widget field = _field(context);
    if (help == null && description == null) {
      return field;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsetsDirectional.only(bottom: AppSizes.s4 + 2),
          child: help == null && label == null
              ? AppDescription(description!)
              : AppInfoLabel(label: label ?? placeholder, help: help, description: description),
        ),
        field,
      ],
    );
  }

  Widget _field(BuildContext context) {
    final AppColors c = context.colors;
    return AppPressable(
      key: const ValueKey<String>('app_select'),
      semanticLabel: label ?? placeholder,
      onPressed: () => showDialog<void>(
        context: context,
        barrierColor: c.scrim,
        builder: (BuildContext dialogContext) => _SelectPicker<T>(
          items: items,
          labelOf: labelOf,
          selected: value,
          onPick: (T item) {
            Navigator.of(dialogContext).pop();
            onChanged(item);
          },
          onAddNew: onAddNew == null
              ? null
              : () {
                  Navigator.of(dialogContext).pop();
                  onAddNew!();
                },
          addNewLabel: addNewLabel,
          title: label ?? placeholder,
        ),
      ),
      builder: (BuildContext context, PressState s) {
        return Container(
          height: 40,
          padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s12),
          decoration: BoxDecoration(
            color: glassInputFill(context),
            borderRadius: BorderRadius.circular(AppSizes.rMd),
            border: Border.all(color: s.focused ? c.accent : c.borderControl),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  value == null ? placeholder : labelOf(value as T),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.body.copyWith(
                    color: value == null ? c.textMuted : c.textPrimary,
                  ),
                ),
              ),
              Icon(AppIcons.chevronsUpDown, size: 16, color: c.textMuted),
            ],
          ),
        );
      },
    );
  }
}

class _SelectPicker<T> extends StatefulWidget {
  const _SelectPicker({
    required this.items,
    required this.labelOf,
    required this.selected,
    required this.onPick,
    required this.title,
    this.onAddNew,
    this.addNewLabel,
  });

  final List<T> items;
  final String Function(T item) labelOf;
  final T? selected;
  final ValueChanged<T> onPick;
  final String title;
  final VoidCallback? onAddNew;
  final String? addNewLabel;

  @override
  State<_SelectPicker<T>> createState() => _SelectPickerState<T>();
}

class _SelectPickerState<T> extends State<_SelectPicker<T>> {
  final TextEditingController _query = TextEditingController();
  int _highlight = 0;

  List<T> get _shown {
    final String q = SearchNormalizer.normalize(_query.text);
    if (q.isEmpty) {
      return widget.items;
    }
    return widget.items
        .where((T i) => SearchNormalizer.normalize(widget.labelOf(i)).contains(q))
        .toList();
  }

  /// Rows the list shows: the items, then the add row when offered.
  int get _rowCount => _shown.length + (widget.onAddNew == null ? 0 : 1);

  void _move(int by) {
    final int count = _rowCount;
    if (count == 0) {
      return;
    }
    setState(() => _highlight = (_highlight + by).clamp(0, count - 1));
  }

  void _chooseHighlighted() {
    final List<T> shown = _shown;
    if (_highlight < shown.length) {
      widget.onPick(shown[_highlight]);
    } else {
      widget.onAddNew?.call();
    }
  }

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _query.dispose();
    super.dispose();
  }

  /// Arrow keys, Enter and Escape belong to the list while the picker is open; the search field
  /// would otherwise use them to move its cursor.
  bool _onKey(KeyEvent event) {
    if (event is! KeyDownEvent || !mounted) {
      return false;
    }
    final LogicalKeyboardKey key = event.logicalKey;
    if (key == LogicalKeyboardKey.arrowDown) {
      _move(1);
      return true;
    }
    if (key == LogicalKeyboardKey.arrowUp) {
      _move(-1);
      return true;
    }
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.numpadEnter) {
      _chooseHighlighted();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<T> shown = _shown;
    return AppDialog(
      title: widget.title,
      body: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            AppTextField(
              key: const ValueKey<String>('app_select_search'),
              controller: _query,
              kind: AppTextFieldKind.search,
              autofocus: true,
              onChanged: (String _) => setState(() => _highlight = 0),
            ),
            const SizedBox(height: AppSizes.s8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 320),
              child: ListView(
                shrinkWrap: true,
                children: <Widget>[
                  for (int i = 0; i < shown.length; i++)
                    AppPressable(
                      key: ValueKey<String>('option_$i'),
                      semanticLabel: widget.labelOf(shown[i]),
                      onPressed: () => widget.onPick(shown[i]),
                      builder: (BuildContext context, PressState s) => Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSizes.s12,
                          vertical: AppSizes.s8,
                        ),
                        color: i == _highlight ? c.primarySoft : AppColors.transparent,
                        child: Text(
                          widget.labelOf(shown[i]),
                          style: context.type.body.copyWith(color: c.textPrimary),
                        ),
                      ),
                    ),
                  if (widget.onAddNew != null)
                    AppPressable(
                      key: const ValueKey<String>('option_add'),
                      semanticLabel: widget.addNewLabel,
                      onPressed: widget.onAddNew,
                      builder: (BuildContext context, PressState s) => Container(
                        padding: const EdgeInsetsDirectional.symmetric(
                          horizontal: AppSizes.s12,
                          vertical: AppSizes.s8,
                        ),
                        color: shown.length == _highlight ? c.primarySoft : AppColors.transparent,
                        child: Text(
                          widget.addNewLabel ?? '',
                          style: context.type.bodyStrong.copyWith(color: c.primary),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.back.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}
