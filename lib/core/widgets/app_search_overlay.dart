import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/widgets/app_glass.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_shortcut.dart';

/// One row of the search overlay.
class SearchOverlayItem {
  const SearchOverlayItem({required this.id, required this.title, this.subtitle, this.icon});

  final String id;
  final String title;
  final Widget? subtitle;
  final IconData? icon;
}

/// A centred search box with results under it. Arrow keys move, Enter opens, Esc closes.
/// The owner supplies results and reacts to [onSelect], [onQuery] and [onClose].
class AppSearchOverlay extends StatefulWidget {
  const AppSearchOverlay({
    required this.placeholder,
    required this.items,
    required this.onQuery,
    required this.onSelect,
    required this.onClose,
    this.actionItem,
    this.emptyText,
    super.key,
  });

  final String placeholder;
  final List<SearchOverlayItem> items;

  /// The last row, always shown (for example "New patient").
  final SearchOverlayItem? actionItem;
  final String? emptyText;
  final ValueChanged<String> onQuery;
  final ValueChanged<SearchOverlayItem> onSelect;
  final VoidCallback onClose;

  @override
  State<AppSearchOverlay> createState() => _AppSearchOverlayState();
}

class _AppSearchOverlayState extends State<AppSearchOverlay> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();
  int _selected = 0;

  List<SearchOverlayItem> get _all => <SearchOverlayItem>[
    ...widget.items,
    if (widget.actionItem != null) widget.actionItem!,
  ];

  @override
  void didUpdateWidget(AppSearchOverlay old) {
    super.didUpdateWidget(old);
    if (_selected >= _all.length) {
      _selected = 0;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _move(int d) {
    final int n = _all.length;
    if (n > 0) {
      setState(() => _selected = (_selected + d) % n < 0 ? n - 1 : (_selected + d) % n);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<SearchOverlayItem> all = _all;
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Align(
        alignment: const Alignment(0, -0.5),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Padding(
            padding: const EdgeInsets.all(AppSizes.s16),
            child: Material(
              color: AppColors.transparent,
              child: AppGlass(
                kind: GlassKind.overlay,
                shadowLevel: 2,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Padding(
                      padding: const EdgeInsets.all(AppSizes.s16),
                      child: Row(
                        children: <Widget>[
                          Icon(AppIcons.search, size: 20, color: c.textMuted),
                          const SizedBox(width: AppSizes.s12),
                          Expanded(
                            child: TextField(
                              key: const ValueKey<String>('overlay_search_field'),
                              controller: _text,
                              focusNode: _focus,
                              autofocus: true,
                              style: context.type.subtitle.copyWith(color: c.textPrimary),
                              cursorColor: c.primary,
                              decoration: InputDecoration(
                                border: InputBorder.none,
                                isDense: true,
                                hintText: widget.placeholder,
                                hintStyle: context.type.subtitle.copyWith(color: c.textMuted),
                              ),
                              onChanged: (String v) {
                                setState(() => _selected = 0);
                                widget.onQuery(v);
                              },
                              onSubmitted: (_) {
                                if (all.isNotEmpty) {
                                  widget.onSelect(all[_selected]);
                                }
                              },
                            ),
                          ),
                          const AppShortcut('Esc'),
                        ],
                      ),
                    ),
                    Divider(height: 1, color: c.border),
                    if (widget.items.isEmpty && widget.emptyText != null)
                      Padding(
                        padding: const EdgeInsets.all(AppSizes.s16),
                        child: Text(
                          widget.emptyText!,
                          style: context.type.body.copyWith(color: c.textMuted),
                        ),
                      ),
                    // The results are a list: solid, whatever the level (FR-014).
                    Flexible(
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(AppSizes.rXl),
                        ),
                        child: ColoredBox(
                          color: c.surfaceRaised,
                          child: ListView(
                            shrinkWrap: true,
                            padding: const EdgeInsets.all(AppSizes.s8),
                            children: <Widget>[
                              for (int i = 0; i < all.length; i++)
                                _Row(
                                  item: all[i],
                                  selected: i == _selected,
                                  onTap: () => widget.onSelect(all[i]),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.item, required this.selected, required this.onTap});

  final SearchOverlayItem item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        key: ValueKey<String>('overlay_row_${item.id}'),
        padding: const EdgeInsetsDirectional.symmetric(
          horizontal: AppSizes.s12,
          vertical: AppSizes.s8,
        ),
        decoration: BoxDecoration(
          color: selected ? c.primarySoft : AppColors.transparent,
          borderRadius: BorderRadius.circular(AppSizes.rMd),
        ),
        child: Row(
          children: <Widget>[
            if (item.icon != null) ...<Widget>[
              Icon(item.icon, size: 18, color: selected ? c.primary : c.textMuted),
              const SizedBox(width: AppSizes.s12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                  ),
                  ?item.subtitle,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
