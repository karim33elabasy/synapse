import 'dart:typed_data';

import 'package:dartz/dartz.dart' show Either;
import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/widgets.dart';
import 'package:synapse/core/approvals/domain/entities/approval.dart';
import 'package:synapse/core/approvals/presentation/ask_approval.dart';
import 'package:synapse/core/auth/current_identity.dart';
import 'package:synapse/core/auth/domain/entities/current_member.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/documents/document_printer.dart';
import 'package:synapse/core/export/xlsx_writer.dart';
import 'package:synapse/core/failure/failure.dart';
import 'package:synapse/core/region/clinic_rules.dart';
import 'package:synapse/core/region/clinic_rules_watcher.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/licence_strings.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/usecases/main_usecase.dart';
import 'package:synapse/core/utils/clinic_time.dart';
import 'package:synapse/core/utils/clock_service.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/services_locator.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/domain/usecases/cash_usecases.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';
import 'package:synapse/features/desk/presentation/widgets/day_panel.dart';
import 'package:synapse/features/doctor_pay/data/local_doctor_pay_datasource.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_lookup.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_repo.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_usecases.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_order.dart';
import 'package:synapse/features/doctor_pay/domain/entities/pay_plan.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/doctor_pay_factory.dart';
import 'package:synapse/features/doctor_pay/presentation/documents/pay_doc_words.dart';
import 'package:synapse/features/doctor_pay/presentation/documents/payout_slip_pdf.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/money_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/payout_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/statement_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';
import 'package:synapse/features/doctor_pay/presentation/statement_pdf.dart';
import 'package:synapse/features/doctor_pay/presentation/statement_text.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_branch_entity.dart';
import 'package:synapse/features/doctors/domain/entities/doctor_entity.dart';
import 'package:synapse/features/doctors/domain/usecases/doctor_usecases.dart';
import 'package:synapse/features/doctors/domain/usecases/period_usecases.dart';

/// The Money tab and a doctor's statement: `doctors.manage` or `doctors.pay` (the owner holds both).
bool canOpenMoney(CurrentMember? m) =>
    m != null && (m.can(Permission.doctorsManage) || m.can(Permission.doctorsPay));

T _or<T>(Either<Failure, T> r, T fallback) => r.fold((Failure _) => fallback, (T v) => v);

/// The clinic day now, `yyyy-MM-dd`.
String _today() =>
    PayDay.of(ClinicTime.at(getIt<ClockService>().now(), ClinicTime.clinicZone).date);

/// Builds the doctor pay screens' factory for the frame (specs/015 US3–US5). [canWrite] is false
/// under a read-only licence; [member] is null without a session (no gating).
DoctorPayFactory buildDoctorPayFactory({
  required CurrentMember? member,
  required bool canWrite,
  ApprovalAsker? approvals,
}) {
  bool can(Permission p) => member == null || member.can(p);
  final bool manage = canWrite && can(Permission.doctorsManage);
  final ClinicRules rules = getIt.isRegistered<ClinicRulesWatcher>()
      ? getIt<ClinicRulesWatcher>().current
      : const ClinicRules();
  // Read when used, not now: the identity is set at sign-in, after the frame is built.
  String branch() => getIt<CurrentIdentity>().branchId;
  Stream<Statement?> statement(String doctorId, String from, String to) =>
      getIt<WatchStatementUsecase>()(
        params: StatementParams(doctorId: doctorId, fromDay: from, toDay: to),
      ).map((Either<Failure, Statement> r) => _or<Statement?>(r, null));
  Stream<List<PayPlan>> plans(String doctorId) => getIt<WatchPayPlansUsecase>()(
    params: doctorId,
  ).map((Either<Failure, List<PayPlan>> r) => _or(r, const <PayPlan>[]));
  Future<String> doctorName(String id) async =>
      _or<DoctorEntity?>(await getIt<WatchDoctorUsecase>()(params: id).first, null)?.name ?? '';
  Future<String?> record(DoctorMoney row) async => (await getIt<RecordDoctorMoneyUsecase>()(
    params: row,
  )).fold((Failure f) => f.messageKey, (_) => null);
  return DoctorPayFactory(
    canPay: canWrite && can(Permission.doctorsPay),
    canSeeEarnings:
        can(Permission.doctorsEarnings) ||
        can(Permission.doctorsManage) ||
        can(Permission.reportsView),
    canSendOrders: canWrite && can(Permission.doctorsPayOrders),
    canManage: manage,
    canOversee: can(Permission.cashOversee),
    canMarkShift: canWrite && (can(Permission.doctorsPay) || can(Permission.queueManage)),
    memberId: member?.memberId,
    branchId: getIt.isRegistered<CurrentIdentity>() ? getIt<CurrentIdentity>().branchId : '',
    today: _today,
    currency: rules.currency,
    adjustReasons: rules.doctorAdjustReasons,
    doctorName: doctorName,
    createMoneyCubit: () => MoneyCubit(
      sources: MoneySources(
        doctors: getIt<WatchDoctorsUsecase>()(params: const WatchDoctorsParams()).map(
          (Either<Failure, List<DoctorEntity>> r) => <MoneyDoctor>[
            for (final DoctorEntity d in _or(r, const <DoctorEntity>[]))
              MoneyDoctor(id: d.id, name: d.name, branchIds: d.branchIds),
          ],
        ),
        balances: getIt<WatchDoctorBalancesUsecase>()(
          params: _today(),
        ).map((Either<Failure, List<DoctorBalance>> r) => _or(r, const <DoctorBalance>[])),
        plans: getIt<WatchCurrentPlansUsecase>()(
          params: _today(),
        ).map((Either<Failure, Map<String, PayPlan>> r) => _or(r, const <String, PayPlan>{})),
        branches: getIt<WatchBranchesUsecase>()(params: const NoParams()).map(
          (Either<Failure, List<DoctorBranchEntity>> r) => <(String, String)>[
            for (final DoctorBranchEntity b in _or(r, const <DoctorBranchEntity>[])) (b.id, b.name),
          ],
        ),
      ),
    ),
    createPayoutCubit: (String doctorId, {bool advance = false, int? orderMinor}) => PayoutCubit(
      doctorId: doctorId,
      orderMinor: orderMinor,
      branchId: branch(),
      today: _today(),
      advanceOnly: advance,
      canManage: manage,
      canOversee: can(Permission.cashOversee),
      payoutLimitMinor: member?.limits.maxDoctorPayoutMinor,
      sources: PayoutSources(
        statement: (String upTo) => statement(doctorId, upTo, upTo),
        plans: plans(doctorId),
        openDay: getIt<WatchOpenDayUsecase>()(
          params: const NoParams(),
        ).map((Either<Failure, CashDayView?> r) => _or<CashDayView?>(r, null)),
        accounts: getIt<WatchCashAccountsUsecase>()(
          params: const NoParams(),
        ).map((Either<Failure, List<CashAccount>> r) => _or(r, const <CashAccount>[])),
        record: (DoctorMoney row) => getIt<RecordDoctorMoneyUsecase>()(params: row),
      ),
    ),
    createStatementCubit: (String doctorId, {String? from, String? to}) => StatementCubit(
      doctorId: doctorId,
      today: _today(),
      weekStart: rules.weekStart,
      from: from,
      to: to,
      sources: StatementSources(
        statement: (String f, String t) => statement(doctorId, f, t),
        plans: plans(doctorId),
        money: getIt<WatchDoctorMoneyUsecase>()(
          params: PayRange(doctorId: doctorId, toDay: '9999-12-31'),
        ).map((Either<Failure, List<DoctorMoney>> r) => _or(r, const <DoctorMoney>[])),
        labels: (List<String> ids) async =>
            _or(await getIt<LoadLineLabelsUsecase>()(params: ids), const <String, LineLabel>{}),
      ),
    ),
    watchDues: () => getIt<WatchDoctorBalancesUsecase>()(params: _today()).map(
      (Either<Failure, List<DoctorBalance>> r) => <String, DoctorBalance>{
        for (final DoctorBalance b in _or(r, const <DoctorBalance>[])) b.doctorId: b,
      },
    ),
    watchOrders: () => getIt<LocalDoctorPayDatasource>().watchOrders(),
    sendOrders: (List<PayOrder> o) => getIt<LocalDoctorPayDatasource>().sendOrders(o),
    markOrderPaid: (String id, String moneyId) =>
        getIt<LocalDoctorPayDatasource>().markOrderPaid(id, moneyId),
    monthEndDues: (String day) async =>
        _or(await getIt<WatchDoctorBalancesUsecase>()(params: day).first, const <DoctorBalance>[]),
    watchTodayShifts: () => getIt<WatchShiftsWorkedUsecase>()(
      params: PayRange(fromDay: _today(), toDay: _today()),
    ).map((Either<Failure, List<ShiftWorked>> r) => _or(r, const <ShiftWorked>[])),
    watchPlans: plans,
    markArrived: (String doctorId) async {
      final String day = _today();
      final int minute = ClinicTime.at(getIt<ClockService>().now(), ClinicTime.clinicZone).minutes;
      final String? period = _or<String?>(
        await getIt<FindShiftPeriodUsecase>()(
          params: ShiftPeriodQuery(
            doctorId: doctorId,
            branchId: branch(),
            day: day,
            minute: minute,
          ),
        ),
        null,
      );
      return (await getIt<MarkShiftUsecase>()(
        params: ShiftMarkParams(
          doctorId: doctorId,
          branchId: branch(),
          date: day,
          how: ShiftHow.manual,
          periodId: period,
        ),
      )).isRight();
    },
    undoArrived: (ShiftWorked shift) async => (await getIt<UndoShiftUsecase>()(
      params: UndoShiftParams(shift: shift, today: _today()),
    )).isRight(),
    record: record,
    printSlip: (BuildContext context, PayoutSaved saved, PayPrintOptions o) async {
      final String screen = context.locale.languageCode;
      final DoctorMoney first = (saved.payout ?? saved.advance)!;
      final PayDocWords words = await PayDocWords.load(o.language, screenLanguage: screen);
      final PayDocHeader? header = _or<PayDocHeader?>(
        await getIt<LoadPayDocHeaderUsecase>()(params: saved.branchId),
        null,
      );
      if (header == null) {
        return false;
      }
      String account = words.t(DoctorPayStrings.payDrawer);
      if (first.cashDayId == null && first.accountId != null) {
        final List<CashAccount> all = _or(
          await getIt<WatchCashAccountsUsecase>()(params: const NoParams()).first,
          const <CashAccount>[],
        );
        for (final CashAccount a in all) {
          if (a.id == first.accountId) {
            account = accountLabel(a, o.language);
          }
        }
      }
      final Uint8List bytes = await PayoutSlipPdf.build(
        saved,
        header: header,
        doctorName: await doctorName(saved.doctorId),
        accountName: account,
        paidBy: member?.displayName ?? '',
        words: words,
        language: o.language,
        a4: o.a4,
      );
      return context.mounted && await _output(context, bytes, 'payout-${first.paidAt}', o.save);
    },
    printStatement: (BuildContext context, Statement s, PayPrintOptions o) async {
      final PayDocHeader? header = _or<PayDocHeader?>(
        await getIt<LoadPayDocHeaderUsecase>()(params: branch()),
        null,
      );
      if (header == null) {
        return false;
      }
      final List<String> lineIds = <String>{
        for (final StatementLine l in s.lines)
          if (l.earning?.invoiceLineId != null) l.earning!.invoiceLineId!,
      }.toList();
      final CurrencyCode cur = CurrencyCode.of(header.currency);
      final List<PayPlan> all = _or(
        await getIt<WatchPayPlansUsecase>()(params: s.doctorId).first,
        const <PayPlan>[],
      );
      final Uint8List bytes = await StatementPdf.build(
        s,
        header: header,
        doctorName: await doctorName(s.doctorId),
        labels: _or(
          await getIt<LoadLineLabelsUsecase>()(params: lineIds),
          const <String, LineLabel>{},
        ),
        planNames: <String>[
          for (final PayPlan p in all)
            if (s.planIds.contains(p.id)) planWords(p, cur),
        ],
        language: o.language,
      );
      return context.mounted &&
          await _output(context, bytes, 'statement-${s.fromDay}-${s.toDay}', o.save);
    },
    // Excel: the same lines and wording as the screen and the PDF (StatementLineText), amounts as
    // numbers in the clinic's currency so the accountant can sum them.
    exportStatementExcel: (BuildContext context, Statement s) async {
      final CurrencyCode cur = CurrencyCode.of(rules.currency);
      final List<String> lineIds = <String>{
        for (final StatementLine l in s.lines)
          if (l.earning?.invoiceLineId != null) l.earning!.invoiceLineId!,
      }.toList();
      final Map<String, LineLabel> labels = _or(
        await getIt<LoadLineLabelsUsecase>()(params: lineIds),
        const <String, LineLabel>{},
      );
      double money(int minor) => minor / cur.scale;
      final bool rtl = context.mounted && context.locale.languageCode != 'en';
      final Uint8List bytes = XlsxWriter.build(
        sheetName: DoctorPayStrings.stmtTitle.tr(),
        rtl: rtl,
        header: <String>[
          DoctorPayStrings.colDate.tr(),
          DoctorPayStrings.colWhat.tr(),
          '',
          DoctorPayStrings.colCollected.tr(),
          DoctorPayStrings.colDeductions.tr(),
          DoctorPayStrings.colRate.tr(),
          DoctorPayStrings.colAmount.tr(),
          DoctorPayStrings.colBalance.tr(),
        ],
        rows: <List<Object?>>[
          for (final StatementLine l in s.lines)
            () {
              final StatementLineText t = StatementLineText.of(l, labels, cur);
              return <Object?>[
                l.date,
                t.what,
                t.detail,
                t.collected,
                t.deductions,
                t.rate,
                money(l.amountMinor),
                money(l.runningMinor),
              ];
            }(),
        ],
      );
      final bool ok = await getIt<DocumentPrinter>().saveFile(
        bytes,
        fileName: 'statement-${s.fromDay}-${s.toDay}.xlsx',
        typeLabel: 'Excel',
        extension: 'xlsx',
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      );
      if (ok && context.mounted) {
        AppToast.show(context, message: ReportStrings.exportSaved.tr(), tone: AppTone.success);
      }
    },
    askApproval: approvals == null || manage
        ? null
        : (
            BuildContext context, {
            required String advanceId,
            required String branchId,
            required int amountMinor,
            required String summary,
          }) => approvals.ask(
            context,
            kind: ApprovalKind.doctorAdvance,
            entity: 'doctor_money',
            entityId: advanceId,
            branchId: branchId,
            amountMinor: amountMinor,
            summary: summary,
            reason: summary.length > 200 ? summary.substring(0, 200) : summary,
          ),
    openCashDay: canWrite && can(Permission.cashManage) ? openCashDay : null,
    openDrawer: () async {
      final CashDayView? d = _or<CashDayView?>(
        await getIt<WatchOpenDayUsecase>()(params: const NoParams()).first,
        null,
      );
      return d == null ? null : (dayId: d.day.id, accountId: d.day.cashAccountId);
    },
  );
}

/// Prints [bytes] (or saves them as a PDF file); under a suspended licence printing says why.
Future<bool> _output(BuildContext context, Uint8List bytes, String name, bool save) async {
  final DocumentPrinter printer = getIt<DocumentPrinter>();
  if (save) {
    return printer.save(bytes, fileName: '$name.pdf');
  }
  if (!printer.canPrint()) {
    if (context.mounted) {
      AppToast.show(context, message: LicenceStrings.printOff.tr(), tone: AppTone.warning);
    }
    return false;
  }
  return printer.print(bytes, name: name);
}
