import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_select.dart';

/// A branch or a doctor that can have its own price.
typedef PriceOwner = ({String id, String name});

/// One list of price exceptions (the branches' or the doctors'): each row can be changed or
/// removed, and "+ Add" picks an owner without a price and uses the shared price input.
class PriceOverrideSection extends StatefulWidget {
  const PriceOverrideSection({
    required this.title,
    required this.help,
    required this.emptyText,
    required this.winsText,
    required this.addLabel,
    required this.ownerLabel,
    required this.keyPrefix,
    required this.owners,
    required this.prices,
    required this.currency,
    required this.onSet,
    super.key,
  });

  final String title;
  final String help;
  final String emptyText;

  /// The line under each row: when this price is the one the patient pays.
  final String winsText;
  final String addLabel;
  final String ownerLabel;
  final String keyPrefix;
  final List<PriceOwner> owners;

  /// Owner id → its own price.
  final Map<String, Money> prices;
  final CurrencyCode currency;

  /// Saves (null removes) an owner's price; true when saved.
  final Future<bool> Function(String ownerId, Money? price) onSet;

  @override
  State<PriceOverrideSection> createState() => _PriceOverrideSectionState();
}

class _PriceOverrideSectionState extends State<PriceOverrideSection> {
  String? _editing;
  bool _adding = false;
  PriceOwner? _newOwner;
  Money? _newPrice;

  Future<void> _save(String ownerId, Money? price) async {
    final bool ok = await widget.onSet(ownerId, price);
    if (ok && mounted) {
      setState(() {
        _editing = null;
        _adding = false;
        _newOwner = null;
        _newPrice = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final List<PriceOwner> withPrice = <PriceOwner>[
      for (final PriceOwner o in widget.owners)
        if (widget.prices[o.id] != null) o,
    ];
    final List<PriceOwner> free = <PriceOwner>[
      for (final PriceOwner o in widget.owners)
        if (widget.prices[o.id] == null) o,
    ];
    return AppSection(
      title: widget.title,
      help: widget.help,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s8,
        children: <Widget>[
          if (withPrice.isEmpty)
            Text(widget.emptyText, style: context.type.caption.copyWith(color: c.textMuted)),
          for (final PriceOwner o in withPrice) _row(context, o),
          if (_adding)
            _addForm(context, free)
          else if (free.isNotEmpty)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: AppButton(
                key: ValueKey<String>('${widget.keyPrefix}_add'),
                label: widget.addLabel,
                icon: AppIcons.add,
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() => _adding = true),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(BuildContext context, PriceOwner o) {
    final AppColors c = context.colors;
    final Money price = widget.prices[o.id]!;
    return Row(
      key: ValueKey<String>('${widget.keyPrefix}_${o.id}'),
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(o.name, style: context.type.bodyStrong.copyWith(color: c.textPrimary)),
              Text(widget.winsText, style: context.type.caption.copyWith(color: c.textMuted)),
            ],
          ),
        ),
        if (_editing == o.id)
          SizedBox(
            width: 160,
            child: AppMoneyField(
              key: ValueKey<String>('${widget.keyPrefix}_edit_${o.id}'),
              currency: widget.currency,
              initial: price,
              autofocus: true,
              onSubmitted: (Money? m) => m == null ? null : _save(o.id, m),
            ),
          )
        else ...<Widget>[
          AppMoney(price),
          AppIconButton(
            key: ValueKey<String>('${widget.keyPrefix}_change_${o.id}'),
            icon: AppIcons.edit,
            tooltip: CatalogStrings.detailEdit.tr(),
            onPressed: () => setState(() => _editing = o.id),
          ),
        ],
        AppIconButton(
          key: ValueKey<String>('${widget.keyPrefix}_remove_${o.id}'),
          icon: AppIcons.close,
          tooltip: CatalogStrings.branchPriceRemove.tr(),
          onPressed: () => _save(o.id, null),
        ),
      ],
    );
  }

  Widget _addForm(BuildContext context, List<PriceOwner> free) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSizes.s8,
      children: <Widget>[
        AppSelect<PriceOwner>(
          key: ValueKey<String>('${widget.keyPrefix}_owner'),
          items: free,
          labelOf: (PriceOwner o) => o.name,
          value: _newOwner,
          placeholder: widget.ownerLabel,
          onChanged: (PriceOwner o) => setState(() => _newOwner = o),
        ),
        AppMoneyField(
          key: ValueKey<String>('${widget.keyPrefix}_price'),
          currency: widget.currency,
          label: CatalogStrings.fieldPrice.tr(),
          onChanged: (Money? m) => setState(() => _newPrice = m),
          onSubmitted: (Money? m) => setState(() => _newPrice = m),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          spacing: AppSizes.s8,
          children: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => setState(() => _adding = false),
            ),
            AppButton(
              key: ValueKey<String>('${widget.keyPrefix}_save'),
              label: CommonStrings.save.tr(),
              onPressed: _newOwner == null || _newPrice == null
                  ? null
                  : () => _save(_newOwner!.id, _newPrice),
            ),
          ],
        ),
      ],
    );
  }
}
