import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/common_strings.dart';
import 'package:synapse/core/theme/app_colors.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/theme/app_typography.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_dialog.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_pickers.dart';
import 'package:synapse/core/widgets/app_states.dart';
import 'package:synapse/core/widgets/app_text_field.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/cash/domain/failures/cash_failures.dart';
import 'package:synapse/features/cash/domain/params/cash_params.dart';
import 'package:synapse/features/cash/presentation/cash_factory.dart';
import 'package:synapse/features/cash/presentation/manager/cash_day_cubit.dart';
import 'package:synapse/features/cash/presentation/widgets/count_input.dart';

/// How the open-day dialog ended.
enum OpenDayOutcome { opened, closePrevious, cancelled }

/// Opens the cash day with a blind count (specs/006 US1): working date, the drawer count, then the last closing
/// is revealed and a reason is asked when they differ. Returns how it ended.
Future<OpenDayOutcome> showOpenDayDialog(BuildContext context) async {
  final CashFactory? f = readCashFactory(context);
  if (f == null || !f.canManage) {
    return OpenDayOutcome.cancelled;
  }
  final String currency = await f.loadCurrency();
  if (!context.mounted) {
    return OpenDayOutcome.cancelled;
  }
  final DateTime now = readClockOr(context).now().toLocal();
  final OpenDayOutcome? r = await showDialog<OpenDayOutcome>(
    context: context,
    barrierColor: context.colors.scrim,
    builder: (_) => BlocProvider<CashDayCubit>(
      create: (_) => f.createCubit(),
      child: OpenDayDialog(currency: CurrencyCode.of(currency), now: now),
    ),
  );
  if (r == OpenDayOutcome.opened && context.mounted) {
    AppToast.show(context, message: CashStrings.dayOpened.tr(), tone: AppTone.success);
  }
  return r ?? OpenDayOutcome.cancelled;
}

/// The clock the screens read; falls back to the system clock when none is provided.
ClockService readClockOr(BuildContext context) {
  try {
    return RepositoryProvider.of<ClockService>(context);
  } on FlutterError {
    return const SystemClockService();
  }
}

class OpenDayDialog extends StatefulWidget {
  const OpenDayDialog({required this.currency, required this.now, super.key});

  final CurrencyCode currency;
  final DateTime now;

  @override
  State<OpenDayDialog> createState() => _OpenDayDialogState();
}

class _OpenDayDialogState extends State<OpenDayDialog> {
  late DateTime _date;
  CountValue? _count = const CountValue(totalMinor: 0);
  int? _previous;
  bool _revealed = false;
  String _reason = '';
  Failure? _failure;

  @override
  void initState() {
    super.initState();
    _date = widget.now;
  }

  String _fmt(int minor) => MoneyFormat.amount(Money(minor, widget.currency));

  String _dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  int get _counted => _count?.totalMinor ?? 0;

  bool get _differs => _revealed && _previous != null && _previous != _counted;

  bool get _canOpen => _revealed && (!_differs || _reason.trim().isNotEmpty);

  /// More than this opening amount asks "is it right?" first (a mistyped zero or pieces box).
  int get _absurdMinor => 1000000 * widget.currency.scale;

  Future<void> _continue(CashDayCubit cubit) async {
    if (_counted > _absurdMinor) {
      final bool right = await showAppConfirm(
        context,
        title: CashStrings.openAbsurdTitle.tr(args: <String>[_fmt(_counted)]),
        body: CashStrings.openAbsurdBody.tr(args: <String>[_fmt(_absurdMinor)]),
        confirmLabel: CashStrings.openAbsurdYes.tr(),
        cancelLabel: CashStrings.openAbsurdChange.tr(),
      );
      if (!right || !mounted) {
        return;
      }
    }
    final int? prev = await cubit.previousClosing();
    if (!mounted) {
      return;
    }
    // Always ask once more with the amount in plain sight; nothing opens by itself.
    setState(() {
      _previous = prev;
      _revealed = true;
    });
  }

  Future<void> _open(CashDayCubit cubit) async {
    final Failure? f = await cubit.openDay(
      OpenDayParams(
        businessDate: _dateKey(_date),
        countedMinor: _counted,
        countDetails: _count?.counts ?? const <int, int>{},
        differenceReason: _differs ? _reason : null,
      ),
    );
    if (!mounted) {
      return;
    }
    if (f == null) {
      Navigator.of(context).pop(OpenDayOutcome.opened);
    } else {
      setState(() => _failure = f);
    }
  }

  Future<void> _pickDate() async {
    final DateTime? d = await showAppDatePicker(
      context,
      initial: _date,
      firstDate: widget.now.subtract(const Duration(days: 7)),
      lastDate: widget.now.add(const Duration(days: 1)),
    );
    if (d != null) {
      setState(() {
        _date = d;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppColors c = context.colors;
    final CashDayCubit cubit = context.read<CashDayCubit>();
    final String lang = context.locale.languageCode;
    return BlocBuilder<CashDayCubit, CashDayState>(
      builder: (BuildContext context, CashDayState s) {
        final Failure? f = _failure;
        return AppDialog(
          title: CashStrings.openTitle.tr(),
          body: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSizes.s12,
            children: <Widget>[
              Text(CashStrings.openIntro.tr()),
              Row(
                children: <Widget>[
                  Icon(AppIcons.calendar, size: 18, color: c.textSecondary),
                  const SizedBox(width: AppSizes.s8),
                  Expanded(
                    child: Text(
                      '${CashStrings.workingDate.tr()}: ${AppFormat.date(_date, lang)}',
                      style: context.type.bodyStrong.copyWith(color: c.textPrimary),
                    ),
                  ),
                  if (!_revealed)
                    AppButton(
                      label: CashStrings.changeDate.tr(),
                      variant: AppButtonVariant.ghost,
                      onPressed: _pickDate,
                    ),
                ],
              ),
              if (!_revealed)
                CountInput(
                  currency: widget.currency,
                  helper: s.settings.countHelper,
                  hidden: s.settings.hiddenDenominations,
                  fieldLabel: CashStrings.openAmountLabel.tr(),
                  onChanged: (CountValue? v) => setState(() => _count = v),
                )
              else
                Row(
                  key: const ValueKey<String>('open_amount_confirm'),
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        CashStrings.openAmountIs.tr(),
                        style: context.type.subtitle.copyWith(color: c.textSecondary),
                      ),
                    ),
                    Text(
                      _fmt(_counted),
                      style: context.type
                          .numeric(context.type.title)
                          .copyWith(color: c.textPrimary),
                    ),
                  ],
                ),
              if (_revealed && _previous != null)
                AppBanner(
                  message: _differs
                      ? '${CashStrings.lastClosing.tr(args: <String>[_fmt(_previous!)])} ${CashStrings.differsFromLast.tr(args: <String>[_fmt((_counted - _previous!).abs())])}'
                      : CashStrings.sameAsLast.tr(),
                  icon: _differs ? AppIcons.warning : AppIcons.checkCircle,
                  fg: _differs ? c.warning : c.success,
                  bg: _differs ? c.warningSoft : c.successSoft,
                ),
              if (_differs)
                AppTextField(
                  key: const ValueKey<String>('open_reason'),
                  label: CashStrings.reasonLabel.tr(),
                  help: CashStrings.reasonHelp.tr(),
                  autofocus: true,
                  onChanged: (String v) => setState(() => _reason = v),
                ),
              if (f != null)
                AppBanner(
                  message: f.messageKey.tr(),
                  icon: AppIcons.error,
                  fg: c.danger,
                  bg: c.dangerSoft,
                  action: f is PreviousDayOpenFailure
                      ? AppButton(
                          label: CashStrings.closePrevious.tr(),
                          variant: AppButtonVariant.soft,
                          onPressed: () => Navigator.of(context).pop(OpenDayOutcome.closePrevious),
                        )
                      : null,
                ),
            ],
          ),
          actions: <Widget>[
            AppButton(
              label: CommonStrings.cancel.tr(),
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(OpenDayOutcome.cancelled),
            ),
            if (_revealed)
              AppButton(
                label: CashStrings.openChangeAmount.tr(),
                variant: AppButtonVariant.ghost,
                onPressed: () => setState(() {
                  _revealed = false;
                  _failure = null;
                }),
              ),
            if (!_revealed)
              AppButton(
                key: const ValueKey<String>('open_continue'),
                label: CashStrings.continueBtn.tr(),
                isLoading: s.busy,
                onPressed: () => _continue(cubit),
              )
            else
              AppButton(
                key: const ValueKey<String>('open_confirm'),
                label: CashStrings.openWith.tr(args: <String>[_fmt(_counted)]),
                isLoading: s.busy,
                disabledReason: CashStrings.openReasonMissing.tr(),
                onPressed: _canOpen ? () => _open(cubit) : null,
              ),
          ],
        );
      },
    );
  }
}
