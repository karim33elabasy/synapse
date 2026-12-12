import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_checkbox.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_money_field.dart';
import 'package:synapse/core/widgets/app_segmented.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/domain/rules/money_rules.dart';
import 'package:synapse/features/billing/presentation/billing_factory.dart';
import 'package:synapse/features/billing/presentation/method_label.dart';

/// What a collect or deposit dialog returns.
class MoneyEntry {
  const MoneyEntry({
    required this.amountMinor,
    required this.methodId,
    this.reference,
    this.useCreditMinor = 0,
  });

  final int amountMinor;
  final String methodId;
  final String? reference;
  final int useCreditMinor;
}

/// Collect (or deposit): an amount, a method, a reference when the method needs one, optional credit,
/// and a preview of where the money goes.
Future<MoneyEntry?> showMoneyEntryDialog(
  BuildContext context, {
  required String title,
  required String currency,
  required List<PaymentMethodEntity> methods,
  required List<OpenInvoice> open,
  required int creditMinor,
  bool deposit = false,
  int? initialMinor,
  String? instalmentNote,
  int? instalmentMinor,
}) {
  final BillingFactory? f = readBillingFactory(context);
  return showDialog<MoneyEntry>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _MoneyEntryDialog(
      title: title,
      currency: CurrencyCode.of(currency),
      methods: methods,
      open: open,
      creditMinor: creditMinor,
      deposit: deposit,
      initialMinor: initialMinor,
      instalmentNote: instalmentNote,
      instalmentMinor: instalmentMinor,
      isDayOpen: f?.isCashDayOpen,
      // The dialog sits on the root navigator, outside the providers that hold the cash factory: the shortcut
      // opens the day with the caller's own context (QA2 F73), which is still mounted while the dialog is up.
      openDay: f?.openCashDay == null ? null : (_) => f!.openCashDay!(context),
      isOwner: f?.isOwner ?? false,
    ),
  );
}

class _MoneyEntryDialog extends StatefulWidget {
  const _MoneyEntryDialog({
    required this.title,
    required this.currency,
    required this.methods,
    required this.open,
    required this.creditMinor,
    required this.deposit,
    this.initialMinor,
    this.instalmentNote,
    this.instalmentMinor,
    this.isDayOpen,
    this.openDay,
    this.isOwner = false,
  });

  /// "Pays the instalment due ..." when the dialog collects an instalment; the usual "pays invoice" lines
  /// are replaced by it (the money goes to that instalment, never to another invoice).
  final String? instalmentNote;

  /// What the instalment asks for; more than that goes to credit.
  final int? instalmentMinor;

  /// Whether this PC's cash day is open; null does not warn (the save still says why it was refused).
  final Future<bool> Function()? isDayOpen;

  /// Opens the cash day (true when it was opened); null when the member may not.
  final Future<bool> Function(BuildContext context)? openDay;

  /// The owner may take money through a method with no destination (a warning); others may not.
  final bool isOwner;

  /// The amount the dialog starts with (an instalment); null starts with everything owed.
  final int? initialMinor;
  final String title;
  final CurrencyCode currency;
  final List<PaymentMethodEntity> methods;
  final List<OpenInvoice> open;
  final int creditMinor;
  final bool deposit;

  @override
  State<_MoneyEntryDialog> createState() => _MoneyEntryDialogState();
}

class _MoneyEntryDialogState extends State<_MoneyEntryDialog> {
  late int _amount =
      widget.initialMinor ??
      (widget.deposit ? 0 : widget.open.fold<int>(0, (int a, OpenInvoice o) => a + o.owedMinor));
  late String _methodId = widget.methods.isEmpty ? '' : widget.methods.first.id;
  String _reference = '';
  bool _useCredit = false;

  /// Null until known (or never known): no warning.
  bool? _dayOpen;

  @override
  void initState() {
    super.initState();
    final Future<bool> Function()? check = widget.isDayOpen;
    if (check != null) {
      check().then((bool v) {
        if (mounted) {
          setState(() => _dayOpen = v);
        }
      }, onError: (_) {});
    }
  }

  /// Cash is picked and the cash day is closed: the reason shows before the amount is typed.
  bool get _cashNeedsDay => _method?.kind == PaymentMethodKind.cash && _dayOpen == false;

  /// A non-cash method whose money has no account to go to yet (F12).
  bool get _noDestination =>
      _method != null && _method!.kind != PaymentMethodKind.cash && _method!.destAccountId == null;

  Future<void> _openDay() async {
    final bool ok = await widget.openDay!(context);
    if (ok && mounted) {
      setState(() => _dayOpen = true);
    }
  }

  String _fmt(int minor) => MoneyFormat.amount(Money(minor, widget.currency));

  PaymentMethodEntity? get _method {
    for (final PaymentMethodEntity m in widget.methods) {
      if (m.id == _methodId) {
        return m;
      }
    }
    return null;
  }

  int get _credit {
    if (!_useCredit) {
      return 0;
    }
    final int owed = widget.open.fold<int>(0, (int a, OpenInvoice o) => a + o.owedMinor);
    return widget.creditMinor < owed ? widget.creditMinor : owed;
  }

  bool get _valid {
    final PaymentMethodEntity? m = _method;
    if (_amount <= 0 && _credit <= 0) {
      return false;
    }
    if (_amount > 0 && (m == null || (m.needsReference && _reference.trim().isEmpty))) {
      return false;
    }
    if (_cashNeedsDay) {
      return false;
    }
    if (_amount > 0 && _noDestination && !widget.isOwner) {
      return false;
    }
    return true;
  }

  /// The first thing missing before the money can be taken (null when nothing is).
  String? get _missing {
    if (_cashNeedsDay) {
      return widget.openDay == null
          ? BillingStrings.entryDayClosedAsk
          : BillingStrings.entryDayClosed;
    }
    if (_noDestination && !widget.isOwner && _amount > 0) {
      return BillingStrings.entryNoDestinationAsk;
    }
    if (_amount <= 0 && _credit <= 0) {
      return BillingStrings.entryNeedAmount;
    }
    if (_amount > 0 && _method == null) {
      return BillingStrings.entryNeedMethod;
    }
    if (_amount > 0 && _method!.needsReference && _reference.trim().isEmpty) {
      return BillingStrings.entryNeedReference;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final String lang = context.locale.languageCode;
    final SplitResult split = PaymentSplit.oldestFirst(widget.open, _amount + _credit);
    return AppDialog(
      title: widget.title,
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppMoneyField(
            key: const ValueKey<String>('entry_amount'),
            currency: widget.currency,
            label: BillingStrings.amount.tr(),
            autofocus: true,
            initial: _amount == 0 ? null : Money(_amount, widget.currency),
            onChanged: (Money? m) => setState(() => _amount = m?.minor ?? 0),
          ),
          if (widget.methods.isNotEmpty)
            AppSegmented<String>(
              label: BillingStrings.method.tr(),
              segments: <AppSegment<String>>[
                for (final PaymentMethodEntity m in widget.methods)
                  AppSegment<String>(value: m.id, label: methodLabel(m, lang)),
              ],
              value: _methodId,
              onChanged: (String v) => setState(() => _methodId = v),
            ),
          if (_cashNeedsDay)
            Column(
              key: const ValueKey<String>('entry_day_closed'),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSizes.s8,
              children: <Widget>[
                AppBanner(
                  message:
                      (widget.openDay == null
                              ? BillingStrings.entryDayClosedAsk
                              : BillingStrings.entryDayClosedBody)
                          .tr(),
                  icon: AppIcons.wallet,
                  fg: c.warning,
                  bg: c.warningSoft,
                ),
                if (widget.openDay != null)
                  AppButton(
                    key: const ValueKey<String>('entry_open_day'),
                    label: CashStrings.openDayToTake.tr(),
                    variant: AppButtonVariant.soft,
                    onPressed: _openDay,
                  ),
              ],
            ),
          if (_noDestination)
            AppBanner(
              key: const ValueKey<String>('entry_no_destination'),
              message:
                  (widget.isOwner
                          ? BillingStrings.entryNoDestinationOwner
                          : BillingStrings.entryNoDestinationAsk)
                      .tr(),
              icon: AppIcons.warning,
              fg: c.warning,
              bg: c.warningSoft,
            ),
          if (_method?.needsReference ?? false)
            AppTextField(
              label: BillingStrings.reference.tr(),
              help: BillingStrings.referenceHelp.tr(),
              onChanged: (String v) => setState(() => _reference = v),
            ),
          if (widget.instalmentNote != null)
            Text(
              widget.instalmentNote!,
              key: const ValueKey<String>('entry_instalment_note'),
              style: context.type.caption.copyWith(color: c.textSecondary),
            ),
          if (widget.instalmentNote != null &&
              widget.instalmentMinor != null &&
              _amount > widget.instalmentMinor!)
            Text(
              BillingStrings.splitCredit.tr(
                args: <String>[_fmt(_amount - widget.instalmentMinor!)],
              ),
              style: context.type.caption.copyWith(color: c.success),
            ),
          if (!widget.deposit && widget.creditMinor > 0 && widget.open.isNotEmpty)
            AppCheckbox(
              value: _useCredit,
              label: BillingStrings.useCredit.tr(args: <String>[_fmt(widget.creditMinor)]),
              onChanged: (bool v) => setState(() => _useCredit = v),
            ),
          if (!widget.deposit && widget.instalmentNote == null)
            for (final (String id, int _) in split.parts)
              Text(
                BillingStrings.splitPays.tr(
                  args: <String>[widget.open.firstWhere((OpenInvoice o) => o.id == id).number],
                ),
                style: context.type.caption.copyWith(color: c.textSecondary),
              ),
          if (split.extraToCreditMinor > 0 && !widget.deposit && widget.instalmentNote == null)
            Text(
              BillingStrings.splitCredit.tr(args: <String>[_fmt(split.extraToCreditMinor)]),
              style: context.type.caption.copyWith(color: c.success),
            ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('entry_confirm'),
          label: widget.deposit
              ? BillingStrings.depositButton.tr()
              : BillingStrings.collectButton.tr(),
          disabledReason: _missing?.tr(),
          onPressed: _valid
              ? () => Navigator.of(context).pop(
                  MoneyEntry(
                    amountMinor: _amount,
                    methodId: _methodId,
                    reference: _reference.trim().isEmpty ? null : _reference.trim(),
                    useCreditMinor: _credit,
                  ),
                )
              : null,
        ),
      ],
    );
  }
}

/// What the refund dialog returns.
class RefundEntry {
  const RefundEntry({required this.amountMinor, required this.toCredit, this.methodId});

  final int amountMinor;
  final bool toCredit;
  final String? methodId;
}

/// Refund of all or part of a payment: the amount (up to [maxMinor]) and where it goes.
Future<RefundEntry?> showRefundDialog(
  BuildContext context, {
  required String currency,
  required int maxMinor,
  required List<PaymentMethodEntity> methods,
  required String? defaultMethodId,
  required bool canGoToCredit,
  int? drawerMinor,
  int creditMinor = 0,
}) {
  return showDialog<RefundEntry>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => _RefundDialog(
      currency: CurrencyCode.of(currency),
      maxMinor: maxMinor,
      methods: methods,
      defaultMethodId: defaultMethodId,
      canGoToCredit: canGoToCredit,
      drawerMinor: drawerMinor,
      creditMinor: creditMinor,
    ),
  );
}

class _RefundDialog extends StatefulWidget {
  const _RefundDialog({
    required this.currency,
    required this.maxMinor,
    required this.methods,
    required this.defaultMethodId,
    required this.canGoToCredit,
    this.drawerMinor,
    this.creditMinor = 0,
  });

  /// What the open cash day's drawer should hold; a cash refund above it is blocked (QA2 F58). Null: unknown.
  final int? drawerMinor;

  /// The patient's credit now: a refund to the patient re-opens the invoice and the credit covers it (QA2 F57).
  final int creditMinor;

  final CurrencyCode currency;
  final int maxMinor;
  final List<PaymentMethodEntity> methods;
  final String? defaultMethodId;
  final bool canGoToCredit;

  @override
  State<_RefundDialog> createState() => _RefundDialogState();
}

class _RefundDialogState extends State<_RefundDialog> {
  late int _amount = widget.maxMinor;
  bool _toCredit = false;
  late String? _methodId =
      widget.defaultMethodId ?? (widget.methods.isEmpty ? null : widget.methods.first.id);

  PaymentMethodEntity? get _method {
    for (final PaymentMethodEntity m in widget.methods) {
      if (m.id == _methodId) {
        return m;
      }
    }
    return null;
  }

  /// A cash refund from the drawer for more than the open day's expected cash (QA2 F58).
  bool get _overDrawer =>
      !_toCredit &&
      widget.drawerMinor != null &&
      _method?.kind == PaymentMethodKind.cash &&
      _amount > widget.drawerMinor!;

  @override
  Widget build(BuildContext context) {
    final String lang = context.locale.languageCode;
    final bool valid =
        _amount > 0 &&
        _amount <= widget.maxMinor &&
        (_toCredit || _methodId != null) &&
        !_overDrawer;
    final int creditCovers = _amount < widget.creditMinor ? _amount : widget.creditMinor;
    return AppDialog(
      title: BillingStrings.refundTitle.tr(),
      body: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSizes.s12,
        children: <Widget>[
          AppMoneyField(
            key: const ValueKey<String>('refund_amount'),
            currency: widget.currency,
            label: BillingStrings.amount.tr(),
            autofocus: true,
            initial: Money(widget.maxMinor, widget.currency),
            onChanged: (Money? m) => setState(() => _amount = m?.minor ?? 0),
          ),
          Text(
            BillingStrings.maxRefund.tr(
              args: <String>[MoneyFormat.amount(Money(widget.maxMinor, widget.currency))],
            ),
            style: context.type.caption.copyWith(color: context.colors.textMuted),
          ),
          if (widget.canGoToCredit)
            AppSegmented<bool>(
              segments: <AppSegment<bool>>[
                AppSegment<bool>(value: false, label: BillingStrings.refundToPatient.tr()),
                AppSegment<bool>(value: true, label: BillingStrings.refundToCredit.tr()),
              ],
              value: _toCredit,
              onChanged: (bool v) => setState(() => _toCredit = v),
            ),
          if (!_toCredit && widget.methods.isNotEmpty)
            AppSegmented<String>(
              label: BillingStrings.method.tr(),
              segments: <AppSegment<String>>[
                for (final PaymentMethodEntity m in widget.methods)
                  AppSegment<String>(value: m.id, label: methodLabel(m, lang)),
              ],
              value: _methodId ?? widget.methods.first.id,
              onChanged: (String v) => setState(() => _methodId = v),
            ),
          if (_overDrawer) ...<Widget>[
            AppBanner(
              key: const ValueKey<String>('refund_over_drawer'),
              message: BillingStrings.refundDrawer.tr(
                args: <String>[MoneyFormat.amount(Money(widget.drawerMinor!, widget.currency))],
              ),
              icon: AppIcons.warning,
              fg: context.colors.warning,
              bg: context.colors.warningSoft,
            ),
            for (final PaymentMethodEntity m
                in widget.methods
                    .where((PaymentMethodEntity m) => m.kind != PaymentMethodKind.cash)
                    .take(1))
              AppButton(
                key: const ValueKey<String>('refund_other_account'),
                label: BillingStrings.refundOtherAccount.tr(),
                variant: AppButtonVariant.soft,
                onPressed: () => setState(() => _methodId = m.id),
              ),
          ],
          if (!_toCredit && widget.canGoToCredit && widget.creditMinor > 0 && creditCovers > 0)
            Text(
              BillingStrings.refundCreditNote.tr(
                args: <String>[
                  MoneyFormat.amount(Money(_amount, widget.currency)),
                  MoneyFormat.amount(Money(widget.creditMinor, widget.currency)),
                  MoneyFormat.amount(Money(widget.creditMinor - creditCovers, widget.currency)),
                ],
              ),
              key: const ValueKey<String>('refund_credit_note'),
              style: context.type.caption.copyWith(color: context.colors.textSecondary),
            ),
        ],
      ),
      actions: <Widget>[
        AppButton(
          label: CommonStrings.cancel.tr(),
          variant: AppButtonVariant.ghost,
          onPressed: () => Navigator.of(context).pop(),
        ),
        AppButton(
          key: const ValueKey<String>('refund_confirm'),
          label: BillingStrings.confirmRefund.tr(),
          disabledReason:
              (_overDrawer
                      ? BillingStrings.refundOtherAccount
                      : _amount <= 0
                      ? BillingStrings.entryNeedAmount
                      : (_amount > widget.maxMinor
                            ? BillingStrings.refundTooMuch
                            : BillingStrings.refundNeedMethod))
                  .tr(),
          onPressed: valid
              ? () => Navigator.of(context).pop(
                  RefundEntry(
                    amountMinor: _amount,
                    toCredit: _toCredit,
                    methodId: _toCredit ? null : _methodId,
                  ),
                )
              : null,
        ),
      ],
    );
  }
}
