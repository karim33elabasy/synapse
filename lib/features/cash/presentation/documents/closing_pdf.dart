import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/auth/system_member.dart';
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/strings/cash_strings.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/strings/expense_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/cash/domain/entities/cash_entities.dart';
import 'package:synapse/features/cash/presentation/cash_labels.dart';

/// A PDF text style (named so the screen-style rules do not read it as a Flutter one).
typedef PdfStyle = pw.TextStyle;

/// The closing report of a cash day (specs/006 US3): A5 or A4 as the clinic chose, in the screen's language,
/// right to left for Arabic. It shows what the receptionist counted, what was expected and the difference.
abstract class ClosingPdf {
  static Future<Uint8List> build(ClosingReport r, {required String language}) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = language == 'ar';
    final PdfPageFormat format = r.paperA4 ? PdfPageFormat.a4 : PdfPageFormat.a5;
    final CurrencyCode cur = CurrencyCode.of(r.currency);
    String money(int minor) => '${MoneyFormat.amount(Money(minor, cur))} ${cur.code}';
    final pw.Document doc = pw.Document(theme: fonts.themeFor(language));
    final pw.ImageProvider? logo = pdfLogo(r.logo);
    final CashDayView v = r.view;
    final CashClosing? c = v.day.closing;

    pw.Widget row(String label, String value, {bool bold = false}) => pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: <pw.Widget>[
        pw.Text(label, style: bold ? const PdfStyle(fontWeight: pw.FontWeight.bold) : null),
        pw.Text(
          value,
          textDirection: pw.TextDirection.ltr,
          style: bold ? const PdfStyle(fontWeight: pw.FontWeight.bold) : null,
        ),
      ],
    );

    String methodText(MethodTotal m) {
      final ({String code, String nameAr, String nameEn}) names =
          r.methodNames[m.methodId] ?? (code: m.kind, nameAr: '', nameEn: '');
      final String tick = m.matches == null
          ? ''
          : ' · ${m.matches! ? CashStrings.reportMatch.tr() : CashStrings.reportNoMatch.tr()}';
      return '${methodNameFor(names, language)} (${m.count})$tick';
    }

    doc.addPage(
      pw.Page(
        pageFormat: format,
        margin: const pw.EdgeInsets.all(28),
        textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (pw.Context _) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: <pw.Widget>[
            pw.Row(
              children: <pw.Widget>[
                if (logo != null)
                  pw.Container(
                    width: 48,
                    height: 48,
                    margin: const pw.EdgeInsets.symmetric(horizontal: 10),
                    child: pw.Image(logo),
                  ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: <pw.Widget>[
                      pw.Text(
                        r.clinicName,
                        style: const PdfStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(r.branchName),
                    ],
                  ),
                ),
              ],
            ),
            pw.Divider(),
            pw.Text(
              CashStrings.reportTitle.tr(),
              style: const PdfStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            row(CashStrings.reportPc.tr(), v.deviceName),
            row(CashStrings.reportDate.tr(), v.day.businessDate),
            row(CashStrings.reportOpenedBy.tr(), memberNameLabel(r.openedByName)),
            if (c != null) row(CashStrings.reportClosedBy.tr(), memberNameLabel(r.closedByName)),
            if (c != null && c.closedElsewhere)
              pw.Text(CashStrings.reportElsewhere.tr(), style: const PdfStyle(fontSize: 9)),
            pw.SizedBox(height: 8),
            row(CashStrings.reviewOpening.tr(), money(v.day.openingMinor)),
            row(CashStrings.reviewCashIn.tr(), money(v.cashInMinor)),
            row(CashStrings.reviewCashOut.tr(), money(v.cashOutMinor)),
            row(CashStrings.reviewTransfers.tr(), money(-v.transfersMinor)),
            if (v.expensesMinor != 0 || v.expenses.isNotEmpty)
              row(ExpenseStrings.closingTitle.tr(), money(-v.expensesMinor)),
            if (v.addedMinor != 0) row(CashStrings.inMoves.tr(), money(v.addedMinor)),
            if (v.doctorPayoutsMinor != 0)
              row(DoctorPayStrings.closingPaidToDoctors.tr(), money(-v.doctorPayoutsMinor)),
            pw.Divider(),
            row(
              CashStrings.reviewExpected.tr(),
              money(c?.expectedMinor ?? v.expectedMinor),
              bold: true,
            ),
            if (c != null) ...<pw.Widget>[
              row(CashStrings.reviewCounted.tr(), money(c.countedMinor), bold: true),
              row(CashStrings.reviewDifference.tr(), money(c.differenceMinor), bold: true),
              if ((c.differenceReason ?? '').isNotEmpty)
                row(CashStrings.reportReason.tr(), c.differenceReason!),
            ],
            if (v.methods.isNotEmpty) ...<pw.Widget>[
              pw.SizedBox(height: 8),
              pw.Text(
                CashStrings.reportMethods.tr(),
                style: const PdfStyle(fontWeight: pw.FontWeight.bold),
              ),
              for (final MethodTotal m in v.methods) row(methodText(m), money(m.totalMinor)),
            ],
            if (v.transfers.isNotEmpty) ...<pw.Widget>[
              pw.SizedBox(height: 8),
              pw.Text(
                CashStrings.reportTransfers.tr(),
                style: const PdfStyle(fontWeight: pw.FontWeight.bold),
              ),
              for (final CashTransfer t in v.transfers)
                row(
                  '${r.accounts[t.toAccountId] == null ? '' : accountLabel(r.accounts[t.toAccountId]!, language)}'
                  '${(t.reason ?? t.note ?? '').isEmpty ? '' : ' · ${t.reason ?? t.note}'}',
                  money(-t.amountMinor),
                ),
            ],
            if (v.expenses.isNotEmpty) ...<pw.Widget>[
              pw.SizedBox(height: 8),
              pw.Text(
                ExpenseStrings.closingTitle.tr(),
                style: const PdfStyle(fontWeight: pw.FontWeight.bold),
              ),
              for (final DayExpense e in v.expenses)
                row(dayExpenseText(e, language), money(-e.amountMinor)),
            ],
            if (v.lateCount > 0) ...<pw.Widget>[
              pw.SizedBox(height: 8),
              row(CashStrings.reportLate.tr(), '${v.lateCount}'),
            ],
            pw.Spacer(),
            pw.Text(
              intl.DateFormat('yyyy-MM-dd HH:mm').format((c?.closedAt ?? v.day.openedAt).toLocal()),
              textDirection: pw.TextDirection.ltr,
              style: const PdfStyle(fontSize: 9),
            ),
          ],
        ),
      ),
    );
    return Uint8List.fromList(await doc.save());
  }
}
