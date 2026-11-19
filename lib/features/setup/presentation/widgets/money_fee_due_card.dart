import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/strings/money_settings_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_card.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/features/settings/presentation/manager/money_settings_cubit.dart';

/// "When does the patient pay?" on the setup guide's money page (specs/012 US7). Saves
/// `settings.money.fee_due` through the same money settings save as Settings › Money and receipts.
/// Until the clinic has saved an answer, the recipe's [recommendedFeeDue] is pre-selected and marked
/// as recommended.
class MoneyFeeDueCard extends StatefulWidget {
  const MoneyFeeDueCard({
    required this.s,
    required this.online,
    required this.reviewMode,
    this.recommendedFeeDue,
    super.key,
  });

  final MoneySettingsState s;
  final bool online;
  final bool reviewMode;

  /// `on_arrival` or `on_visit`, from the clinic's recipe; null when there is none.
  final String? recommendedFeeDue;

  @override
  State<MoneyFeeDueCard> createState() => _MoneyFeeDueCardState();
}

class _MoneyFeeDueCardState extends State<MoneyFeeDueCard> {
  bool? _picked;

  bool? get _recommendedOnArrival => switch (widget.recommendedFeeDue) {
    'on_arrival' => true,
    'on_visit' => false,
    _ => null,
  };

  /// What the clinic saved, else (outside review mode) the recipe's answer.
  bool get _value {
    final bool saved = widget.s.money.feeDueSaved;
    if (_picked != null) {
      return _picked!;
    }
    if (!saved && !widget.reviewMode && _recommendedOnArrival != null) {
      return _recommendedOnArrival!;
    }
    return widget.s.money.feeDueOnArrival;
  }

  String _label(bool onArrival) {
    final String text =
        (onArrival ? MoneySettingsStrings.feeOnArrival : MoneySettingsStrings.feeOnVisit).tr();
    final bool recommended = !widget.reviewMode && _recommendedOnArrival == onArrival;
    return recommended ? MoneySettingsStrings.feeRecommended.tr(args: <String>[text]) : text;
  }

  @override
  Widget build(BuildContext context) {
    final MoneySettingsCubit cubit = context.read<MoneySettingsCubit>();
    final bool value = _value;
    final bool changed = !widget.s.money.feeDueSaved || value != widget.s.money.feeDueOnArrival;
    return AppSection(
      title: MoneySettingsStrings.feeDueQuestion.tr(),
      description: widget.reviewMode ? null : MoneySettingsStrings.feeDueDesc.tr(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppSegmented<bool>(
            key: const ValueKey<String>('money_page_fee_due'),
            segments: <AppSegment<bool>>[
              AppSegment<bool>(value: true, label: _label(true)),
              AppSegment<bool>(value: false, label: _label(false)),
            ],
            value: value,
            onChanged: (bool v) => setState(() => _picked = v),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: AppButton(
              key: const ValueKey<String>('money_page_fee_due_save'),
              label: MoneySettingsStrings.saveButton.tr(),
              isLoading: widget.s.busy,
              onPressed: widget.online && !widget.s.busy && changed
                  ? () =>
                        unawaited(cubit.saveMoney(widget.s.money.copyWith(feeDueOnArrival: value)))
                  : null,
            ),
          ),
        ],
      ),
    );
  }
}
