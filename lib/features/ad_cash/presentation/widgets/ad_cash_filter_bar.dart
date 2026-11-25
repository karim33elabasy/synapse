import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/ad_cash_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/widgets/app_date_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/ad_cash/domain/entities/ad_report_filter.dart';

enum _Preset { lastMonth, thisMonth, last3, custom }

/// The period (month presets and two dates, specs/018 ui-contract "Period") and who is counted ("Who").
class AdCashFilterBar extends StatefulWidget {
  const AdCashFilterBar({
    required this.filter,
    required this.today,
    required this.onChanged,
    super.key,
  });

  final AdReportFilter filter;
  final DateTime today;
  final ValueChanged<AdReportFilter> onChanged;

  @override
  State<AdCashFilterBar> createState() => _AdCashFilterBarState();
}

class _AdCashFilterBarState extends State<AdCashFilterBar> {
  late final TextEditingController _from = TextEditingController(
    text: DateInput.format(widget.filter.from),
  );
  late final TextEditingController _to = TextEditingController(
    text: DateInput.format(widget.filter.to),
  );

  @override
  void didUpdateWidget(AdCashFilterBar old) {
    super.didUpdateWidget(old);
    if (old.filter.from != widget.filter.from &&
        DateInput.parse(_from.text) != widget.filter.from) {
      _from.text = DateInput.format(widget.filter.from);
    }
    if (old.filter.to != widget.filter.to && DateInput.parse(_to.text) != widget.filter.to) {
      _to.text = DateInput.format(widget.filter.to);
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  AdReportFilter _of(_Preset p) => switch (p) {
    _Preset.lastMonth => AdReportFilter.lastMonth(widget.today),
    _Preset.thisMonth => AdReportFilter.thisMonth(widget.today),
    _Preset.last3 => AdReportFilter.last3Months(widget.today),
    _Preset.custom => widget.filter,
  }.copyWith(withReturning: widget.filter.withReturning);

  _Preset get _preset {
    for (final _Preset p in <_Preset>[_Preset.lastMonth, _Preset.thisMonth, _Preset.last3]) {
      if (_of(p) == widget.filter) {
        return p;
      }
    }
    return _Preset.custom;
  }

  @override
  Widget build(BuildContext context) {
    final AdReportFilter f = widget.filter;
    return Wrap(
      spacing: AppSizes.s16,
      runSpacing: AppSizes.s12,
      crossAxisAlignment: WrapCrossAlignment.end,
      children: <Widget>[
        AppSegmented<_Preset>(
          key: const ValueKey<String>('adcash_period'),
          label: AdCashStrings.periodLabel.tr(),
          help: AdCashStrings.periodHelp.tr(),
          segments: <AppSegment<_Preset>>[
            AppSegment<_Preset>(
              value: _Preset.lastMonth,
              label: AdCashStrings.periodLastMonth.tr(),
            ),
            AppSegment<_Preset>(
              value: _Preset.thisMonth,
              label: AdCashStrings.periodThisMonth.tr(),
            ),
            AppSegment<_Preset>(value: _Preset.last3, label: AdCashStrings.periodLast3.tr()),
            AppSegment<_Preset>(value: _Preset.custom, label: AdCashStrings.periodCustom.tr()),
          ],
          value: _preset,
          onChanged: (_Preset p) => widget.onChanged(_of(p)),
        ),
        SizedBox(
          width: 160,
          child: AppDateField(
            key: const ValueKey<String>('adcash_from'),
            controller: _from,
            label: AdCashStrings.periodFrom.tr(),
            help: AdCashStrings.periodFromHelp.tr(),
            lastDate: widget.today,
            onDateParsed: (DateTime? d) {
              if (d != null) {
                widget.onChanged(f.copyWith(from: d));
              }
            },
          ),
        ),
        SizedBox(
          width: 160,
          child: AppDateField(
            key: const ValueKey<String>('adcash_to'),
            controller: _to,
            label: AdCashStrings.periodTo.tr(),
            help: AdCashStrings.periodToHelp.tr(),
            lastDate: widget.today,
            onDateParsed: (DateTime? d) {
              if (d != null) {
                widget.onChanged(f.copyWith(to: d));
              }
            },
          ),
        ),
        AppSegmented<bool>(
          key: const ValueKey<String>('adcash_who'),
          label: AdCashStrings.whoLabel.tr(),
          help: AdCashStrings.whoHelp.tr(),
          segments: <AppSegment<bool>>[
            AppSegment<bool>(value: false, label: AdCashStrings.whoNew.tr()),
            AppSegment<bool>(value: true, label: AdCashStrings.whoWithReturning.tr()),
          ],
          value: f.withReturning,
          onChanged: (bool v) => widget.onChanged(f.copyWith(withReturning: v)),
        ),
        if (!f.isValid)
          Text(
            AdCashStrings.periodInvalid.tr(),
            key: const ValueKey<String>('adcash_period_invalid'),
            style: context.type.caption.copyWith(color: context.colors.danger),
          ),
      ],
    );
  }
}
