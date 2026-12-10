import 'dart:async';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:synapse/core/router/app_routes.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icon_button.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_order.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';
import 'package:synapse/features/doctor_pay/presentation/payout_sheet.dart';

/// Keeps what each doctor is due and today's shift marks for the desk's doctor cards, with one
/// subscription for the whole desk (specs/015 US3 T033, T027 "Doctor arrived").
class DoctorDuesScope extends StatefulWidget {
  const DoctorDuesScope({required this.child, super.key});

  final Widget child;

  static _DuesData? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DuesData>();

  @override
  State<DoctorDuesScope> createState() => _DoctorDuesScopeState();
}

class _DoctorDuesScopeState extends State<DoctorDuesScope> {
  final List<StreamSubscription<Object?>> _subs = <StreamSubscription<Object?>>[];
  Map<String, DoctorBalance> _dues = const <String, DoctorBalance>{};
  List<PayOrder> _orders = const <PayOrder>[];
  List<ShiftWorked> _shifts = const <ShiftWorked>[];
  DoctorPayFactory? _factory;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_factory != null) {
      return;
    }
    final DoctorPayFactory? f = readDoctorPayFactory(context);
    _factory = f;
    if (f == null) {
      return;
    }
    if (f.canPay) {
      if (f.canSeeEarnings) {
        _subs.add(
          f.watchDues().listen((Map<String, DoctorBalance> d) => setState(() => _dues = d)),
        );
      }
      final Stream<List<PayOrder>>? orders = f.watchOrders?.call();
      if (orders != null) {
        _subs.add(orders.listen((List<PayOrder> o) => setState(() => _orders = o)));
      }
    }
    if (f.canMarkShift) {
      _subs.add(f.watchTodayShifts().listen((List<ShiftWorked> s) => setState(() => _shifts = s)));
    }
  }

  @override
  void dispose() {
    for (final StreamSubscription<Object?> s in _subs) {
      unawaited(s.cancel());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _DuesData(
    factory: _factory,
    dues: _dues,
    orders: _orders,
    shifts: _shifts,
    child: widget.child,
  );
}

class _DuesData extends InheritedWidget {
  const _DuesData({
    required this.factory,
    required this.dues,
    required this.orders,
    required this.shifts,
    required super.child,
  });

  final DoctorPayFactory? factory;
  final Map<String, DoctorBalance> dues;
  final List<PayOrder> orders;
  final List<ShiftWorked> shifts;

  @override
  bool updateShouldNotify(_DuesData old) =>
      old.dues != dues || old.orders != orders || old.shifts != shifts || old.factory != factory;
}

/// The doctor card's pay line (review C item 20):
/// - an open month-end pay order: «أمر صرف: 12,500 (لحد 2026-10-31)», which opens the payout prefilled;
/// - a daily or on-request doctor whose day is over (no one inside, waiting or still booked):
///   "Due 1,450 · Pay" and «كشف اليوم» (today's statement, to print and sign);
/// - a monthly doctor: «شهري · بيتصرف يوم 1», with no pay button.
/// Shows nothing when nothing is due or the member may not pay.
class DoctorDueButton extends StatelessWidget {
  const DoctorDueButton({required this.doctorId, required this.dayOver, super.key});

  final String doctorId;
  final bool dayOver;

  @override
  Widget build(BuildContext context) {
    final _DuesData? d = DoctorDuesScope._of(context);
    final DoctorPayFactory? f = d?.factory;
    if (d == null || f == null || !f.canPay) {
      return const SizedBox.shrink();
    }
    final CurrencyCode cur = CurrencyCode.of(f.currency);
    final PayOrder? order = d.orders.where((PayOrder o) => o.doctorId == doctorId).firstOrNull;
    if (order != null) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
        child: AppButton(
          key: ValueKey<String>('doctor_order_$doctorId'),
          label: DoctorPayStrings.deskPayOrder.tr(
            args: <String>[payMoney(order.amountMinor, cur), order.periodTo],
          ),
          icon: AppIcons.wallet,
          variant: AppButtonVariant.secondary,
          expand: true,
          onPressed: () => unawaited(openPayoutSheet(context, doctorId, order: order)),
        ),
      );
    }
    final DoctorBalance? b = d.dues[doctorId];
    if (b == null) {
      return const SizedBox.shrink();
    }
    if (!b.paidAtDesk) {
      return Padding(
        padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
        child: Text(
          DoctorPayStrings.deskMonthly.tr(
            args: <String>[b.payDay == null ? DoctorPayStrings.deskMonthEnd.tr() : '${b.payDay}'],
          ),
          style: context.type.caption.copyWith(color: context.colors.textSecondary),
        ),
      );
    }
    final int due = b.dueMinor;
    if (!dayOver || due <= 0) {
      return const SizedBox.shrink();
    }
    final String today = f.today();
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: AppSizes.s8),
      child: Row(
        spacing: AppSizes.s8,
        children: <Widget>[
          Expanded(
            child: AppButton(
              key: ValueKey<String>('doctor_due_$doctorId'),
              label: DoctorPayStrings.deskDue.tr(args: <String>[payMoney(due, cur)]),
              icon: AppIcons.wallet,
              variant: AppButtonVariant.secondary,
              expand: true,
              onPressed: () => unawaited(openPayoutSheet(context, doctorId)),
            ),
          ),
          AppIconButton(
            key: ValueKey<String>('doctor_day_sheet_$doctorId'),
            icon: AppIcons.receipt,
            tooltip: DoctorPayStrings.deskDaySheetHelp.tr(),
            onPressed: () => context.go(AppRoutes.moneyDoctorOf(doctorId, from: today, to: today)),
          ),
        ],
      ),
    );
  }
}

/// The doctor card's menu: "Doctor arrived" for a shift with no patient yet, and its Undo the same
/// day. Null-sized when the member may not mark shifts.
class DoctorShiftMenu extends StatelessWidget {
  const DoctorShiftMenu({required this.doctorId, super.key});

  final String doctorId;

  @override
  Widget build(BuildContext context) {
    final _DuesData? d = DoctorDuesScope._of(context);
    final DoctorPayFactory? f = d?.factory;
    if (f == null || !f.canMarkShift) {
      return const SizedBox.shrink();
    }
    final AppColors c = context.colors;
    final String today = f.today();
    ShiftWorked? manual;
    for (final ShiftWorked s in d!.shifts) {
      if (s.doctorId == doctorId && s.date == today && s.how == ShiftHow.manual && !s.undone) {
        manual = s;
      }
    }
    Future<void> run(Future<bool> Function() action, String done) async {
      final bool ok = await action();
      if (context.mounted) {
        AppToast.show(
          context,
          message: ok ? done : DoctorPayStrings.errUndoShift.tr(),
          tone: ok ? AppTone.success : AppTone.warning,
        );
      }
    }

    MenuItemButton item(Key key, IconData icon, String label, VoidCallback onPressed) =>
        MenuItemButton(
          key: key,
          leadingIcon: Icon(icon, size: AppSizes.iconDesktop, color: c.textSecondary),
          onPressed: onPressed,
          child: Text(label, style: context.type.body.copyWith(color: c.textPrimary)),
        );
    final ShiftWorked? undo = manual;
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll<Color>(c.surface),
        surfaceTintColor: const WidgetStatePropertyAll<Color>(AppColors.transparent),
        side: WidgetStatePropertyAll<BorderSide>(BorderSide(color: c.border)),
      ),
      menuChildren: <Widget>[
        item(
          ValueKey<String>('doctor_arrived_$doctorId'),
          AppIcons.checkCircle,
          DoctorPayStrings.deskArrived.tr(),
          () =>
              unawaited(run(() => f.markArrived(doctorId), DoctorPayStrings.deskArrivedDone.tr())),
        ),
        if (undo != null)
          item(
            ValueKey<String>('doctor_arrived_undo_$doctorId'),
            AppIcons.undo,
            DoctorPayStrings.deskUndoArrived.tr(),
            () => unawaited(run(() => f.undoArrived(undo), DoctorPayStrings.revDone.tr())),
          ),
      ],
      builder: (BuildContext context, MenuController controller, Widget? _) => AppIconButton(
        key: ValueKey<String>('doctor_menu_$doctorId'),
        icon: AppIcons.more,
        tooltip: DoctorPayStrings.deskMenu.tr(),
        onPressed: () => controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
