import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/strings/counted.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_order.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';

/// «تسوية الشهر» (review C item 20): every monthly doctor with money due up to the month's end, ticked
/// by default; «ابعتي أوامر الصرف» sends one pay order each, which reception pays from the doctor's
/// card. An order is one row per doctor and month, so sending twice (or from two PCs) merges.
Future<void> showMonthEndDialog(BuildContext context) async {
  final DoctorPayFactory? f = readDoctorPayFactory(context);
  if (f == null || !f.canSendOrders || f.sendOrders == null || f.monthEndDues == null) {
    return;
  }
  final bool? sent = await showDialog<bool>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _MonthEndDialog(factory: f),
  );
  if (sent == true && context.mounted) {
    AppToast.show(context, message: DoctorPayStrings.ordersSent.tr(), tone: AppTone.success);
  }
}

class _MonthEndDialog extends StatefulWidget {
  const _MonthEndDialog({required this.factory});

  final DoctorPayFactory factory;

  @override
  State<_MonthEndDialog> createState() => _MonthEndDialogState();
}

class _MonthEndDialogState extends State<_MonthEndDialog> {
  late final String _thisEnd = PayDay.monthEnd(widget.factory.today());
  late final String _lastEnd = PayDay.add(PayDay.monthStart(widget.factory.today()), -1);
  late final String _day = widget.factory.today();

  /// "Today" is offered when it is not already a month end: every doctor owed money gets an order to pay today,
  /// whatever their schedule (a cashier without the earnings view pays only against an order).
  bool get _offersToday => _day != _thisEnd && _day != _lastEnd;
  late String _end = _lastEnd;
  List<({DoctorBalance b, String name})>? _rows;
  final Set<String> _picked = <String>{};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    setState(() => _rows = null);
    final String end = _end;
    final List<DoctorBalance> all = await widget.factory.monthEndDues!(end);
    final List<({DoctorBalance b, String name})> rows = <({DoctorBalance b, String name})>[
      for (final DoctorBalance b in all)
        if ((b.payEvery == PayEvery.month || end == _day) && b.dueMinor > 0)
          (b: b, name: await widget.factory.doctorName(b.doctorId)),
    ];
    if (!mounted || end != _end) {
      return;
    }
    setState(() {
      _rows = rows;
      _picked
        ..clear()
        ..addAll(rows.map((({DoctorBalance b, String name}) r) => r.b.doctorId));
    });
  }

  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await _sendOrders();
    } on Object {
      // Never silent (QA fix B): nothing was sent, say so and keep the list.
      if (mounted) {
        setState(() => _busy = false);
        AppToast.show(context, message: DoctorPayStrings.errMoney.tr(), tone: AppTone.danger);
      }
    }
  }

  Future<void> _sendOrders() async {
    await widget.factory.sendOrders!(<PayOrder>[
      for (final ({DoctorBalance b, String name}) r in _rows!)
        if (_picked.contains(r.b.doctorId))
          PayOrder(
            id: '',
            doctorId: r.b.doctorId,
            branchId: widget.factory.branchId.isEmpty ? null : widget.factory.branchId,
            periodFrom: PayDay.monthStart(_end),
            periodTo: _end,
            amountMinor: r.b.dueMinor,
          ),
    ]);
    if (mounted) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final CurrencyCode cur = CurrencyCode.of(widget.factory.currency);
    final List<({DoctorBalance b, String name})>? rows = _rows;
    return AppDialog(
      title: DoctorPayStrings.ordersTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          Text(
            DoctorPayStrings.ordersHelp.tr(),
            style: context.type.body.copyWith(color: context.colors.textSecondary),
          ),
          AppSegmented<String>(
            label: DoctorPayStrings.ordersMonth.tr(),
            segments: <AppSegment<String>>[
              AppSegment<String>(value: _lastEnd, label: _lastEnd),
              AppSegment<String>(value: _thisEnd, label: _thisEnd),
              if (_offersToday)
                AppSegment<String>(value: _day, label: DoctorPayStrings.ordersToday.tr()),
            ],
            value: _end,
            onChanged: (String v) {
              _end = v;
              unawaited(_load());
            },
          ),
          if (rows == null)
            const AppSkeleton(rows: 3)
          else if (rows.isEmpty)
            Text(DoctorPayStrings.ordersNone.tr())
          else
            for (final ({DoctorBalance b, String name}) r in rows)
              AppCheckbox(
                value: _picked.contains(r.b.doctorId),
                label: '${r.name} · ${payMoney(r.b.dueMinor, cur)}',
                onChanged: (bool v) =>
                    setState(() => v ? _picked.add(r.b.doctorId) : _picked.remove(r.b.doctorId)),
              ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(false),
        ),
        AppButton(
          key: const ValueKey<String>('orders_send'),
          label: DoctorPayStrings.ordersSend.counted(_picked.length),
          isLoading: _busy,
          disabledReason: DoctorPayStrings.ordersNone.tr(),
          onPressed: rows == null || _picked.isEmpty || _busy ? null : _send,
        ),
      ],
    );
  }
}
