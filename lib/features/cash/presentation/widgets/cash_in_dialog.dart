import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';

/// Where money put into the drawer came from, with its words.
const Map<String, String> cashInSources = <String, String>{
  'change': CashStrings.inSourceChange,
  'owner': CashStrings.inSourceOwner,
  'safe': CashStrings.inSourceSafe,
  'bank': CashStrings.inSourceBank,
  'other': CashStrings.inSourceOther,
};

/// «دخّلي فلوس للدرج» (review C item 20): money into this PC's open drawer, its source and a required
/// reason. It adds to the expected cash; the owner confirms it later.
Future<bool> showCashInDialog(BuildContext context) async {
  final CashFactory? f = readCashFactory(context);
  if (f == null || !f.canCashIn || f.cashIn == null) {
    return false;
  }
  final String currency = await f.loadCurrency();
  if (!context.mounted) {
    return false;
  }
  final bool? done = await showDialog<bool>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _CashInDialog(factory: f, currency: CurrencyCode.of(currency)),
  );
  if (done == true && context.mounted) {
    AppToast.show(context, message: CashStrings.inDone.tr(), tone: AppTone.success);
  }
  return done ?? false;
}

class _CashInDialog extends StatefulWidget {
  const _CashInDialog({required this.factory, required this.currency});

  final CashFactory factory;
  final CurrencyCode currency;

  @override
  State<_CashInDialog> createState() => _CashInDialogState();
}

class _CashInDialogState extends State<_CashInDialog> {
  String _source = 'change';
  int _amount = 0;
  String _reason = '';
  String? _error;
  bool _busy = false;

  Future<void> _save() async {
    setState(() => _busy = true);
    final String? err = await widget.factory.cashIn!(_amount, _source, _reason);
    if (!mounted) {
      return;
    }
    if (err == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _busy = false;
        _error = err;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final bool valid = _amount > 0 && _reason.trim().isNotEmpty;
    return AppDialog(
      title: CashStrings.inAction.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(CashStrings.inHelp.tr(), style: context.type.body.copyWith(color: c.textSecondary)),
          AppSegmented<String>(
            label: CashStrings.inFrom.tr(),
            segments: <AppSegment<String>>[
              for (final MapEntry<String, String> e in cashInSources.entries)
                AppSegment<String>(value: e.key, label: e.value.tr()),
            ],
            value: _source,
            onChanged: (String v) => setState(() => _source = v),
          ),
          AppMoneyField(
            currency: widget.currency,
            label: CashStrings.inAmount.tr(),
            autofocus: true,
            onChanged: (Money? m) => setState(() => _amount = m?.minor ?? 0),
          ),
          AppTextField(
            label: CashStrings.inReason.tr(),
            help: CashStrings.inReasonHelp.tr(),
            onChanged: (String v) => setState(() => _reason = v),
          ),
          if (_error != null)
            AppBanner(message: _error!.tr(), icon: AppIcons.error, fg: c.danger, bg: c.dangerSoft),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          key: const ValueKey<String>('cash_in_save'),
          label: CashStrings.inSave.tr(),
          isLoading: _busy,
          disabledReason:
              (_amount <= 0 ? CashStrings.transferNeedAmount : CashStrings.inReasonNeeded).tr(),
          onPressed: valid && !_busy ? _save : null,
        ),
      ],
    );
  }
}

/// The owner's list of money put into drawers, each with «أيوه، وصلت» / «لأ، مش مني». Hidden when
/// there is nothing to answer or the member may not oversee cash.
class CashInConfirmSection extends StatefulWidget {
  const CashInConfirmSection({required this.currency, super.key});

  final CurrencyCode currency;

  @override
  State<CashInConfirmSection> createState() => _CashInConfirmSectionState();
}

class _CashInConfirmSectionState extends State<CashInConfirmSection> {
  Stream<List<CashInRow>>? _rows;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final CashFactory? f = readCashFactory(context);
    if (_rows == null && f != null && f.canOversee) {
      _rows = f.watchCashInsToConfirm?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final Stream<List<CashInRow>>? rows = _rows;
    if (rows == null) {
      return const SizedBox.shrink();
    }
    return StreamBuilder<List<CashInRow>>(
      stream: rows,
      builder: (BuildContext context, AsyncSnapshot<List<CashInRow>> s) {
        final List<CashInRow> list = s.data ?? const <CashInRow>[];
        if (list.isEmpty) {
          return const SizedBox.shrink();
        }
        final CashFactory f = readCashFactory(context)!;
        return AppSection(
          icon: AppIcons.money,
          title: CashStrings.inConfirmTitle.tr(),
          help: CashStrings.inConfirmNoBody.tr(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s8,
            children: <Widget>[
              for (final CashInRow r in list)
                Row(
                  spacing: AppSizes.s8,
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        CashStrings.inConfirmLine.tr(
                          args: <String>[
                            MoneyFormat.amount(Money(r.amountMinor, widget.currency)),
                            (cashInSources[r.source] ?? CashStrings.inSourceOther).tr(),
                            r.who,
                            r.reason,
                          ],
                        ),
                      ),
                    ),
                    AppButton(
                      label: CashStrings.inConfirmOk.tr(),
                      variant: AppButtonVariant.secondary,
                      onPressed: () => unawaited(_answer(context, f, r.id, ok: true)),
                    ),
                    AppButton(
                      label: CashStrings.inConfirmNo.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: () => unawaited(_answer(context, f, r.id, ok: false)),
                    ),
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

/// The owner's answer to money put into a drawer. A failure is said, never swallowed (QA fix B).
Future<void> _answer(BuildContext context, CashFactory f, String id, {required bool ok}) async {
  try {
    await f.confirmCashIn?.call(id, ok: ok);
  } on Object {
    if (context.mounted) {
      AppToast.show(context, message: CashStrings.errConfirmIn.tr(), tone: AppTone.danger);
    }
  }
}
