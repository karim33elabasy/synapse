import 'package:easy_localization/easy_localization.dart' hide TextDirection;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_info_tip.dart';

/// One column of an [AppTreeTable] (after the name column).
class AppTreeColumn {
  const AppTreeColumn({
    required this.label,
    this.help,
    this.width = 112,
    this.numeric = true,
    this.sortable = true,
    this.optional = false,
  });

  final String label;

  /// What the column counts, shown in an info tip on its heading (the help rule).
  final String? help;
  final double width;
  final bool numeric;
  final bool sortable;

  /// Left out when the table is narrower than [AppTreeTable.narrowBelow]; the screen shows it in the row's detail.
  final bool optional;
}

/// One row of an [AppTreeTable]; a parent's figures are given by the caller (a campaign is the sum of its ads).
class AppTreeRow {
  const AppTreeRow({
    required this.id,
    required this.title,
    required this.cells,
    this.sortValues = const <Comparable<Object>?>[],
    this.children = const <AppTreeRow>[],
    this.subtitle,
    this.marks = const <Widget>[],
    this.trailing,
    this.pinned = false,
  });

  final String id;
  final String title;

  /// One widget per column of [AppTreeTable.columns] (dashes included).
  final List<Widget> cells;

  /// One value per column for sorting; null sorts last.
  final List<Comparable<Object>?> sortValues;
  final List<AppTreeRow> children;

  /// A muted line under the title ("Also touched 1 person").
  final String? subtitle;

  /// `AppValueMark`s after the title ("removed").
  final List<Widget> marks;

  /// An action at the end of the name cell ("People ›").
  final Widget? trailing;

  /// Stays last whatever the sort (the totals row).
  final bool pinned;
}

/// An expandable table of levels (campaign → ad set → ad, specs/018 ui-contract): the first column stays in place
/// while the figures scroll sideways; sorting a column sorts each level inside its parent, so the tree keeps its
/// shape; the reading-forward arrow opens a row and the other closes it (→ / ← in English, mirrored in Arabic),
/// Enter or Space toggles. Each name cell tells a screen reader its level and whether it is open.
class AppTreeTable extends StatefulWidget {
  const AppTreeTable({
    required this.nameLabel,
    required this.columns,
    required this.rows,
    this.nameHelp,
    this.initiallyExpanded = const <String>{},
    this.nameWidth = 280,
    this.narrowBelow = 900,
    this.semanticLabel,
    super.key,
  });

  final String nameLabel;
  final String? nameHelp;
  final List<AppTreeColumn> columns;
  final List<AppTreeRow> rows;
  final Set<String> initiallyExpanded;
  final double nameWidth;
  final double narrowBelow;
  final String? semanticLabel;

  @override
  State<AppTreeTable> createState() => _AppTreeTableState();
}

class _AppTreeTableState extends State<AppTreeTable> {
  late final Set<String> _open = <String>{...widget.initiallyExpanded};
  final ScrollController _scroll = ScrollController();
  int? _sortColumn;
  bool _ascending = false;

  static const double _indent = AppSizes.s24;
  static const double _headerHeight = AppSizes.rowDesktop;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _toggle(String id, {bool? open}) {
    setState(() {
      final bool next = open ?? !_open.contains(id);
      if (next) {
        _open.add(id);
      } else {
        _open.remove(id);
      }
    });
  }

  void _sort(int column) {
    setState(() {
      if (_sortColumn == column) {
        _ascending = !_ascending;
      } else {
        _sortColumn = column;
        _ascending = false;
      }
    });
  }

  List<AppTreeRow> _sorted(List<AppTreeRow> rows) {
    final int? col = _sortColumn;
    if (col == null) {
      return rows;
    }
    Comparable<Object>? v(AppTreeRow r) => col < r.sortValues.length ? r.sortValues[col] : null;
    final List<AppTreeRow> out = <AppTreeRow>[...rows];
    out.sort((AppTreeRow a, AppTreeRow b) {
      if (a.pinned != b.pinned) {
        return a.pinned ? 1 : -1;
      }
      final Comparable<Object>? x = v(a);
      final Comparable<Object>? y = v(b);
      if (x == null || y == null) {
        return x == null ? (y == null ? 0 : 1) : -1;
      }
      final int c = x.compareTo(y);
      return _ascending ? c : -c;
    });
    return out;
  }

  void _flatten(List<AppTreeRow> rows, int level, List<({AppTreeRow row, int level})> out) {
    for (final AppTreeRow r in _sorted(rows)) {
      out.add((row: r, level: level));
      if (r.children.isNotEmpty && _open.contains(r.id)) {
        _flatten(r.children, level + 1, out);
      }
    }
  }

  double _height(AppTreeRow r) =>
      r.subtitle == null ? AppSizes.rowDesktop : AppSizes.s64 - AppSizes.s4;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final bool narrow = box.maxWidth < widget.narrowBelow;
        final List<int> shown = <int>[
          for (int i = 0; i < widget.columns.length; i++)
            if (!narrow || !widget.columns[i].optional) i,
        ];
        final List<({AppTreeRow row, int level})> flat = <({AppTreeRow row, int level})>[];
        _flatten(widget.rows, 0, flat);
        final double nameWidth = narrow ? widget.nameWidth * 0.7 : widget.nameWidth;
        return Semantics(
          container: true,
          label: widget.semanticLabel,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SizedBox(
                width: nameWidth,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    _HeaderCell(
                      label: widget.nameLabel,
                      help: widget.nameHelp,
                      numeric: false,
                      height: _headerHeight,
                    ),
                    for (final ({AppTreeRow row, int level}) e in flat)
                      _nameCell(context, e.row, e.level),
                  ],
                ),
              ),
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    border: BorderDirectional(start: BorderSide(color: c.border)),
                  ),
                  child: Scrollbar(
                    controller: _scroll,
                    child: SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              for (final int i in shown)
                                SizedBox(
                                  width: widget.columns[i].width,
                                  child: _HeaderCell(
                                    label: widget.columns[i].label,
                                    help: widget.columns[i].help,
                                    numeric: widget.columns[i].numeric,
                                    height: _headerHeight,
                                    sorted: _sortColumn == i ? (_ascending ? 1 : -1) : 0,
                                    onSort: widget.columns[i].sortable ? () => _sort(i) : null,
                                  ),
                                ),
                            ],
                          ),
                          for (final ({AppTreeRow row, int level}) e in flat)
                            _valueRow(context, e.row, e.level, shown),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  BoxDecoration _rowDecoration(AppColors c, AppTreeRow r) => BoxDecoration(
    color: r.pinned ? c.surfaceSunken : c.surface,
    border: BorderDirectional(bottom: BorderSide(color: c.border)),
  );

  Widget _valueRow(BuildContext context, AppTreeRow r, int level, List<int> shown) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final TextStyle style = t.numeric(level == 0 || r.pinned ? t.bodyStrong : t.body);
    return Container(
      height: _height(r),
      decoration: _rowDecoration(c, r),
      child: Row(
        children: <Widget>[
          for (final int i in shown)
            SizedBox(
              width: widget.columns[i].width,
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s12),
                child: Align(
                  alignment: widget.columns[i].numeric
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  child: Semantics(
                    label: widget.columns[i].label,
                    child: DefaultTextStyle.merge(
                      style: style,
                      child: i < r.cells.length ? r.cells[i] : const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _nameCell(BuildContext context, AppTreeRow r, int level) {
    final AppColors c = context.colors;
    final AppTypography t = context.type;
    final bool parent = r.children.isNotEmpty;
    final bool open = _open.contains(r.id);
    final bool rtl = Directionality.of(context) == TextDirection.rtl;
    final LogicalKeyboardKey forward = rtl
        ? LogicalKeyboardKey.arrowLeft
        : LogicalKeyboardKey.arrowRight;
    final LogicalKeyboardKey back = rtl
        ? LogicalKeyboardKey.arrowRight
        : LogicalKeyboardKey.arrowLeft;
    final String? sub = r.subtitle;
    return Focus(
      canRequestFocus: parent,
      onKeyEvent: (FocusNode node, KeyEvent e) {
        if (!parent || e is KeyUpEvent) {
          return KeyEventResult.ignored;
        }
        if (e.logicalKey == forward) {
          _toggle(r.id, open: true);
        } else if (e.logicalKey == back) {
          _toggle(r.id, open: false);
        } else if (e.logicalKey == LogicalKeyboardKey.enter ||
            e.logicalKey == LogicalKeyboardKey.space) {
          _toggle(r.id);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Builder(
        builder: (BuildContext context) {
          final bool focused = Focus.of(context).hasFocus;
          return Semantics(
            label: r.title,
            hint: CommonStrings.treeLevel.tr(args: <String>['${level + 1}']),
            expanded: parent ? open : null,
            button: parent,
            onTap: parent ? () => _toggle(r.id) : null,
            child: Container(
              height: _height(r),
              decoration: _rowDecoration(c, r).copyWith(
                border: focused
                    ? Border.all(color: c.primary, width: AppSizes.s2)
                    : BorderDirectional(bottom: BorderSide(color: c.border)),
              ),
              padding: EdgeInsetsDirectional.only(
                start: AppSizes.s8 + level * _indent,
                end: AppSizes.s8,
              ),
              child: Row(
                spacing: AppSizes.s4,
                children: <Widget>[
                  SizedBox(
                    width: AppSizes.s24,
                    child: parent
                        ? InkWell(
                            borderRadius: BorderRadius.circular(AppSizes.rSm),
                            onTap: () => _toggle(r.id),
                            child: ExcludeSemantics(
                              child: Icon(
                                open ? AppIcons.chevronDown : AppIcons.chevronEnd(context),
                                size: AppSizes.s16 + AppSizes.s2,
                                color: c.textMuted,
                              ),
                            ),
                          )
                        : null,
                  ),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Row(
                          spacing: AppSizes.s4 + AppSizes.s2,
                          children: <Widget>[
                            Flexible(
                              child: Text(
                                r.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: level == 0 || r.pinned ? t.bodyStrong : t.body,
                              ),
                            ),
                            // A mark gives way before the row overflows (long Arabic words in a narrow table).
                            for (final Widget m in r.marks) Flexible(child: m),
                          ],
                        ),
                        if (sub != null)
                          Text(
                            sub,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: t.caption.copyWith(color: c.textMuted),
                          ),
                      ],
                    ),
                  ),
                  ?r.trailing,
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.label,
    required this.numeric,
    required this.height,
    this.help,
    this.sorted = 0,
    this.onSort,
  });

  final String label;
  final String? help;
  final bool numeric;
  final double height;

  /// 1 ascending, -1 descending, 0 not sorted by this column.
  final int sorted;
  final VoidCallback? onSort;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String? why = help;
    final Widget text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: context.type.caption.copyWith(color: c.textSecondary, fontWeight: FontWeight.w500),
    );
    return Container(
      height: height,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSizes.s12),
      decoration: BoxDecoration(
        color: c.surface,
        border: BorderDirectional(bottom: BorderSide(color: c.border)),
      ),
      child: Row(
        mainAxisAlignment: numeric ? MainAxisAlignment.end : MainAxisAlignment.start,
        spacing: AppSizes.s4,
        children: <Widget>[
          Flexible(
            child: onSort == null
                ? text
                : Semantics(
                    button: true,
                    child: InkWell(onTap: onSort, child: text),
                  ),
          ),
          if (sorted != 0)
            Icon(
              sorted > 0 ? AppIcons.moveUp : AppIcons.moveDown,
              size: AppSizes.s12,
              color: c.textSecondary,
            ),
          if (why != null && why.isNotEmpty) AppInfoTip(title: label, body: why),
        ],
      ),
    );
  }
}
