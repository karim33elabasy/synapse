import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/billing/domain/rules/discount_math.dart';
import 'package:synapse/features/billing/presentation/widgets/billing_reasons.dart';

/// A discount as chosen: how much and why. [spec] null means "remove the discount".
class DiscountEntry {
  const DiscountEntry({required this.spec, this.reasonCode, this.reasonText});

  final DiscountSpec? spec;
  final String? reasonCode;
  final String? reasonText;
}

/// Reads "7", "7.5" or "7,25" as basis points (700, 750, 725); null when it is not a percent.
int? percentToBp(String text) {
  final RegExpMatch? m = RegExp(r'^(\d{1,3})(?:[.,](\d{1,2}))?$').firstMatch(text.trim());
  if (m == null) {
    return null;
  }
  final int whole = int.parse(m.group(1)!);
  final String frac = (m.group(2) ?? '').padRight(2, '0');
  final int bp = whole * 100 + (frac.isEmpty ? 0 : int.parse(frac));
  return bp > 10000 ? null : bp;
}

/// Asks for a discount by amount or percent and a reason (from [reasons], or typed).
Future<DiscountEntry?> showDiscountDialog(
  BuildContext context, {
  required String title,
  required String currency,
  required List<Reason> reasons,
  required int? limitPct,
  DiscountSpec? initial,
  String? initialReasonCode,
}) {
  return showDialog<DiscountEntry>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _DiscountDialog(
      title: title,
      currency: CurrencyCode.of(currency),
      reasons: reasons.where((Reason r) => !r.hidden).toList(),
      limitPct: limitPct,
      initial: initial,
      initialReasonCode: initialReasonCode,
    ),
  );
}

class _DiscountDialog extends StatefulWidget {
  const _DiscountDialog({
    required this.title,
    required this.currency,
    required this.reasons,
    required this.limitPct,
    required this.initial,
    required this.initialReasonCode,
  });

  final String title;
  final CurrencyCode currency;
  final List<Reason> reasons;
  final int? limitPct;
  final DiscountSpec? initial;
  final String? initialReasonCode;

  @override
  State<_DiscountDialog> createState() => _DiscountDialogState();
}

class _DiscountDialogState extends State<_DiscountDialog> {
  late bool _percent = widget.initial?.percentBp != null;
  late int _amount = widget.initial?.amountMinor ?? 0;
  late final TextEditingController _pct = TextEditingController(
    text: widget.initial?.percentBp == null ? '' : (widget.initial!.percentBp! / 100).toString(),
  );
  late String? _reason = widget.initialReasonCode;
  final TextEditingController _typed = TextEditingController();

  @override
  void dispose() {
    _pct.dispose();
    _typed.dispose();
    super.dispose();
  }

  DiscountSpec? get _spec {
    if (_percent) {
      final int? bp = percentToBp(_pct.text);
      return bp == null || bp == 0 ? null : DiscountSpec.percent(bp);
    }
    return _amount <= 0 ? null : DiscountSpec.amount(_amount);
  }

  bool get _valid =>
      _spec != null && _reason != null && (_reason != 'other' || _typed.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final AppColors c = context.colors;
    return AppDialog(
      title: widget.title,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSegmented<bool>(
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: false, label: BillingStrings.discountAmount.tr()),
              AppSegment<bool>(value: true, label: BillingStrings.discountPercent.tr()),
            ],
            value: _percent,
            onChanged: (bool v) => setState(() => _percent = v),
          ),
          if (_percent)
            AppTextField(
              key: const ValueKey<String>('discount_percent'),
              controller: _pct,
              label: BillingStrings.discountValuePercent.tr(),
              autofocus: true,
              ltr: true,
              onChanged: (_) => setState(() {}),
            )
          else
            AppMoneyField(
              key: const ValueKey<String>('discount_amount'),
              currency: widget.currency,
              label: BillingStrings.discountAmount.tr(),
              autofocus: true,
              initial: _amount == 0 ? null : Money(_amount, widget.currency),
              onChanged: (Money? m) => setState(() => _amount = m?.minor ?? 0),
            ),
          if (widget.limitPct != null)
            Text(
              BillingStrings.yourLimit.tr(args: <String>['${widget.limitPct}']),
              style: context.type.caption.copyWith(color: c.textMuted),
            ),
          AppSegmented<String>(
            label: BillingStrings.discountReasonLabel.tr(),
            segments: <AppSegment<String>>[
              for (final Reason r in widget.reasons)
                AppSegment<String>(value: r.code, label: reasonLabel(r, 'discount', lang)),
              AppSegment<String>(value: 'other', label: BillingStrings.reasonOther.tr()),
            ],
            value: _reason ?? '',
            onChanged: (String v) => setState(() => _reason = v),
          ),
          if (_reason == 'other')
            AppTextField(
              controller: _typed,
              label: BillingStrings.discountReasonLabel.tr(),
              maxLength: 200,
              onChanged: (_) => setState(() {}),
            ),
        ],
      ),
      actions: <Widget>[
        if (widget.initial != null)
          AppButton(
            label: BillingStrings.discountRemove.tr(),
            variant: AppButtonVariant.ghost,
            onPressed: () => Navigator.of(context).pop(const DiscountEntry(spec: null)),
          ),
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('discount_apply'),
          label: BillingStrings.discountApply.tr(),
          onPressed: _valid
              ? () {
                  final Reason? r = widget.reasons.cast<Reason?>().firstWhere(
                    (Reason? x) => x!.code == _reason,
                    orElse: () => null,
                  );
                  Navigator.of(context).pop(
                    DiscountEntry(
                      spec: _spec,
                      reasonCode: _reason,
                      reasonText: _reason == 'other'
                          ? _typed.text.trim()
                          : (r == null ? _reason : reasonLabel(r, 'discount', lang)),
                    ),
                  );
                }
              : null,
        ),
      ],
    );
  }
}
