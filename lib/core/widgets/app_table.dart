import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_motion.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/theme/density.dart';

class AppTableColumn<T> {
  const AppTableColumn({
    required this.label,
    required this.cell,
    this.flex = 1,
    this.endAligned = false,
  });

  final String label;
  final Widget Function(BuildContext context, T item) cell;
  final int flex;

  /// Numbers and amounts are end-aligned.
  final bool endAligned;
}

/// The data table: sticky header, hover, keyboard (arrows move, Enter opens), and a
/// one-time highlight for a row that was just added or changed.
class AppTable<T> extends StatefulWidget {
  const AppTable({
    required this.columns,
    required this.items,
    required this.idOf,
    required this.onOpen,
    this.highlightedId,
    this.focusNode,
    this.autofocus = false,
    this.scrollController,
    super.key,
  });

  final List<AppTableColumn<T>> columns;
  final List<T> items;
  final String Function(T item) idOf;
  final ValueChanged<T> onOpen;

  /// Row to flash once (a patient just registered or changed).
  final String? highlightedId;
  final FocusNode? focusNode;
  final bool autofocus;

  /// Lets the caller scroll the rows (the gallery's frame meter); the table owns one when null.
  final ScrollController? scrollController;

  @override
  State<AppTable<T>> createState() => _AppTableState<T>();
}

class _AppTableState<T> extends State<AppTable<T>> {
  int _selected = -1;
  ScrollController? _ownScroll;
  ScrollController get _scroll => widget.scrollController ?? (_ownScroll ??= ScrollController());

  @override
  void didUpdateWidget(AppTable<T> old) {
    super.didUpdateWidget(old);
    if (_selected >= widget.items.length) {
      _selected = widget.items.length - 1;
    }
  }

  @override
  void dispose() {
    _ownScroll?.dispose();
    super.dispose();
  }

  void _move(int delta) {
    if (widget.items.isEmpty) {
      return;
    }
    setState(() => _selected = (_selected + delta).clamp(0, widget.items.length - 1));
    final double row = AppDensity.rowHeight(context);
    final double target = _selected * row;
    if (_scroll.hasClients) {
      final double top = _scroll.offset;
      final double bottom = top + _scroll.position.viewportDimension - row;
      if (target < top) {
        _scroll.jumpTo(target);
      } else if (target > bottom) {
        _scroll.jumpTo(target - _scroll.position.viewportDimension + row);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final double rowHeight = AppDensity.rowHeight(context);
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(AppSizes.rLg),
        border: Border.all(color: c.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: <Widget>[
          Container(
            height: 40,
            color: c.surfaceSunken,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s16),
            child: Row(
              children: <Widget>[
                for (final AppTableColumn<T> col in widget.columns)
                  Expanded(
                    flex: col.flex,
                    child: Align(
                      alignment: col.endAligned
                          ? AlignmentDirectional.centerEnd
                          : AlignmentDirectional.centerStart,
                      child: Text(
                        col.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.caption.copyWith(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: Focus(
              focusNode: widget.focusNode,
              autofocus: widget.autofocus,
              onKeyEvent: (FocusNode node, KeyEvent e) {
                if (e is KeyUpEvent) {
                  return KeyEventResult.ignored;
                }
                if (e.logicalKey == LogicalKeyboardKey.arrowDown) {
                  _move(1);
                  return KeyEventResult.handled;
                }
                if (e.logicalKey == LogicalKeyboardKey.arrowUp) {
                  _move(-1);
                  return KeyEventResult.handled;
                }
                if (e.logicalKey == LogicalKeyboardKey.enter && _selected >= 0) {
                  widget.onOpen(widget.items[_selected]);
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: ListView.builder(
                controller: _scroll,
                itemExtent: rowHeight,
                itemCount: widget.items.length,
                itemBuilder: (BuildContext context, int i) {
                  final T item = widget.items[i];
                  final String id = widget.idOf(item);
                  return _Row<T>(
                    key: ValueKey<String>('row_$id'),
                    item: item,
                    columns: widget.columns,
                    selected: i == _selected,
                    highlight: id == widget.highlightedId,
                    onTap: () {
                      setState(() => _selected = i);
                      widget.onOpen(item);
                    },
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row<T> extends StatefulWidget {
  const _Row({
    required this.item,
    required this.columns,
    required this.selected,
    required this.highlight,
    required this.onTap,
    super.key,
  });

  final T item;
  final List<AppTableColumn<T>> columns;
  final bool selected;
  final bool highlight;
  final VoidCallback onTap;

  @override
  State<_Row<T>> createState() => _RowState<T>();
}

class _RowState<T> extends State<_Row<T>> with SingleTickerProviderStateMixin {
  bool _hovered = false;
  late final AnimationController _flash = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    if (widget.highlight) {
      _flash.forward();
    }
  }

  @override
  void didUpdateWidget(_Row<T> old) {
    super.didUpdateWidget(old);
    if (widget.highlight && !old.highlight) {
      _flash.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: AnimatedBuilder(
          animation: _flash,
          builder: (BuildContext context, Widget? child) {
            final double flash = _flash.isAnimating ? (1 - _flash.value) : 0;
            final Color base = widget.selected
                ? c.primarySoft
                : (_hovered
                      ? Color.alphaBlend(c.primarySoft.withValues(alpha: 0.5), c.surface)
                      : c.surface);
            return AnimatedContainer(
              duration: AppMotion.of(context, AppMotion.instant),
              decoration: BoxDecoration(
                color: Color.lerp(base, c.primarySoft, flash),
                border: BorderDirectional(
                  bottom: BorderSide(color: c.border),
                  start: BorderSide(
                    color: widget.selected ? c.primary : AppColors.transparent,
                    width: 3,
                  ),
                ),
              ),
              padding: const EdgeInsetsDirectional.only(start: AppSizes.s16 - 3, end: AppSizes.s16),
              child: child,
            );
          },
          child: Row(
            children: <Widget>[
              for (final AppTableColumn<T> col in widget.columns)
                Expanded(
                  flex: col.flex,
                  child: Align(
                    alignment: col.endAligned
                        ? AlignmentDirectional.centerEnd
                        : AlignmentDirectional.centerStart,
                    child: col.cell(context, widget.item),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
