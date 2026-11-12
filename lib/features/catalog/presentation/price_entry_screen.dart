import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/catalog_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_page_header.dart';
import 'package:synapse/features/catalog/domain/entities/service_entity.dart';
import 'package:synapse/features/catalog/presentation/manager/price_entry_cubit.dart';

/// Enter prices: Enter saves the price and moves to the next row, Shift+Enter moves back, Esc leaves.
/// A blank row is skipped. The header counts what still needs a price.
class PriceEntryScreen extends StatefulWidget {
  const PriceEntryScreen({super.key});

  @override
  State<PriceEntryScreen> createState() => _PriceEntryScreenState();
}

class _PriceEntryScreenState extends State<PriceEntryScreen> {
  final Map<String, FocusNode> _nodes = <String, FocusNode>{};
  List<String> _order = <String>[];

  FocusNode _nodeFor(String id) => _nodes.putIfAbsent(id, FocusNode.new);

  @override
  void dispose() {
    for (final FocusNode n in _nodes.values) {
      n.dispose();
    }
    super.dispose();
  }

  void _move(int from, int by) {
    final int to = from + by;
    if (to < 0 || to >= _order.length) {
      return;
    }
    _nodeFor(_order[to]).requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<PriceEntryCubit, PriceEntryState>(
      builder: (BuildContext context, PriceEntryState state) {
        _order = <String>[for (final ServiceEntity s in state.services) s.id];
        final CurrencyCode? currency = state.currency;
        return Focus(
          onKeyEvent: (FocusNode node, KeyEvent event) {
            if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
              context.go(AppRoutes.catalog);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              AppPageHeader(
                leading: AppIconButton(
                  key: const ValueKey<String>('back_from_prices'),
                  icon: AppIcons.back(context),
                  tooltip: CommonStrings.back.tr(),
                  onPressed: () => context.go(AppRoutes.catalog),
                ),
                title: CatalogStrings.priceEntryTitle.tr(),
                subtitle: CatalogStrings.priceEntryRemaining.tr(
                  args: <String>['${state.remaining}'],
                ),
              ),
              Expanded(
                child: currency == null
                    ? const SizedBox.shrink()
                    : ListView.separated(
                        itemCount: state.services.length,
                        separatorBuilder: (_, _) => const SizedBox(height: AppSizes.s8),
                        itemBuilder: (BuildContext context, int i) {
                          final ServiceEntity s = state.services[i];
                          return _PriceRow(
                            key: ValueKey<String>('price_row_${s.id}'),
                            service: s,
                            currency: currency,
                            focusNode: _nodeFor(s.id),
                            onEnter: (Money? money) async {
                              final PriceEntryCubit cubit = context.read<PriceEntryCubit>();
                              if (money != null) {
                                await cubit.save(s, money);
                              }
                              _move(i, _isShiftPressed() ? -1 : 1);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  bool _isShiftPressed() => HardwareKeyboard.instance.isShiftPressed;
}

class _PriceRow extends StatelessWidget {
  const _PriceRow({
    required this.service,
    required this.currency,
    required this.focusNode,
    required this.onEnter,
    super.key,
  });

  final ServiceEntity service;
  final CurrencyCode currency;
  final FocusNode focusNode;
  final void Function(Money? money) onEnter;

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    return Row(
      children: <Widget>[
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                service.displayName(lang),
                style: context.type.bodyStrong.copyWith(color: c.textPrimary),
              ),
              Text(
                service.departmentName ?? '',
                style: context.type.caption.copyWith(color: c.textMuted),
              ),
            ],
          ),
        ),
        if (service.needsPrice)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: AppSizes.s8),
            child: AppStatusChip(
              label: CatalogStrings.priceNeeds.tr(),
              tone: AppTone.warning,
              icon: AppIcons.warning,
            ),
          ),
        SizedBox(
          width: 200,
          child: AppMoneyField(
            currency: currency,
            initial: service.clinicPrice,
            focusNode: focusNode,
            onSubmitted: onEnter,
          ),
        ),
      ],
    );
  }
}
