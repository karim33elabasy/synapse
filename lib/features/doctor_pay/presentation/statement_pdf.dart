import 'dart:typed_data';

import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_lookup.dart';
import 'package:synapse/features/doctor_pay/domain/entities/statement.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/documents/pay_doc_words.dart';
import 'package:synapse/features/doctor_pay/presentation/documents/pay_pdf_parts.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';
import 'package:synapse/features/doctor_pay/presentation/statement_text.dart';

/// The doctor's statement as an A4 PDF with the clinic header (specs/015 US4 T039): the same lines
/// and totals as the screen, so the printed closing balance is the one on screen.
abstract final class StatementPdf {
  static Future<Uint8List> build(
    Statement s, {
    required PayDocHeader header,
    required String doctorName,
    required Map<String, LineLabel> labels,
    required List<String> planNames,
    required String language,
    PayDocWords words = PayDocWords.screen,
    DateTime? printedAt,
  }) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = language == 'ar';
    final CurrencyCode cur = CurrencyCode.of(header.currency);
    String money(int minor) => payMoney(minor, cur);
    String day(String d) => DateInput.format(PayDay.parse(d));
    const PdfStyle small = PdfStyle(fontSize: 8);
    const PdfStyle bold = PdfStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
    pw.Widget cell(String text, {bool end = false, PdfStyle style = small}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      child: pw.Text(
        text,
        style: style,
        textAlign: end ? pw.TextAlign.right : null,
        textDirection: end ? pw.TextDirection.ltr : null,
      ),
    );
    final List<String> heads = <String>[
      words.t(DoctorPayStrings.colDate),
      words.t(DoctorPayStrings.colWhat),
      words.t(DoctorPayStrings.colCollected),
      words.t(DoctorPayStrings.colDeductions),
      words.t(DoctorPayStrings.colRate),
      words.t(DoctorPayStrings.colAmount),
      words.t(DoctorPayStrings.colBalance),
    ];
    final List<(String, int)> totals = <(String, int)>[
      (DoctorPayStrings.totEarned, s.sharesMinor),
      (DoctorPayStrings.totSteps, s.stepsMinor),
      (DoctorPayStrings.totFees, s.feesMinor),
      (DoctorPayStrings.totFixed, s.fixedMinor),
      (DoctorPayStrings.totTopUp, s.topUpMinor),
      (DoctorPayStrings.totAdjustments, s.adjustmentsMinor),
      (DoctorPayStrings.totPaid, -s.payoutsMinor),
      (DoctorPayStrings.totWithheld, s.withheldMinor),
      (DoctorPayStrings.totAdvances, -s.advancesMinor),
      (DoctorPayStrings.totRecovered, s.recoveredMinor),
      (DoctorPayStrings.totAdvanceLeft, s.advanceLeftMinor),
    ];
    final pw.Document doc = pw.Document(theme: fonts.themeFor(language));
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        header: (pw.Context c) =>
            c.pageNumber == 1 ? PayPdfParts.header(header) : pw.Text(doctorName, style: small),
        footer: (pw.Context c) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(
              intl.DateFormat('yyyy-MM-dd HH:mm').format(printedAt ?? DateTime.now()),
              textDirection: pw.TextDirection.ltr,
              style: small,
            ),
            pw.Text(<int>[c.pageNumber, c.pagesCount].join(' / '), style: small),
          ],
        ),
        build: (pw.Context _) => <pw.Widget>[
          pw.Divider(),
          pw.Text(
            words.t(DoctorPayStrings.stmtTitle, args: <String>[doctorName]),
            style: const PdfStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(
            <String>[day(s.fromDay), day(s.toDay)].join(' – '),
            textDirection: pw.TextDirection.ltr,
          ),
          if (planNames.isNotEmpty)
            pw.Text(words.t(DoctorPayStrings.stmtPlans, args: <String>[planNames.join(' ; ')])),
          pw.SizedBox(height: 6),
          PayPdfParts.row(words.t(DoctorPayStrings.stmtOpening), money(s.openingMinor), bold: true),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(width: 0.3, color: PdfColors.grey600),
            columnWidths: const <int, pw.TableColumnWidth>{
              0: pw.FlexColumnWidth(1.1),
              1: pw.FlexColumnWidth(3.2),
              2: pw.FlexColumnWidth(1.4),
              3: pw.FlexColumnWidth(1.4),
              4: pw.FlexColumnWidth(0.9),
              5: pw.FlexColumnWidth(1.4),
              6: pw.FlexColumnWidth(1.4),
            },
            children: <pw.TableRow>[
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: <pw.Widget>[for (final String h in heads) cell(h, style: bold)],
              ),
              for (final StatementLine l in s.lines)
                _row(l, StatementLineText.of(l, labels, cur, words: words), cell, money, day),
            ],
          ),
          pw.SizedBox(height: 8),
          for (final (String key, int v) in totals)
            if (v != 0) PayPdfParts.row(words.t(key), money(v), size: 9),
          pw.Divider(),
          PayPdfParts.row(words.t(DoctorPayStrings.stmtClosing), money(s.closingMinor), bold: true),
          if (s.stillToComeMinor != 0)
            PayPdfParts.row(words.t(DoctorPayStrings.stmtStillToCome), money(s.stillToComeMinor)),
          if (s.instalmentsToComeMinor != 0)
            PayPdfParts.row(
              words.t(DoctorPayStrings.stmtFromInstalments),
              money(s.instalmentsToComeMinor),
              size: 9,
            ),
          if (s.stepsToComeMinor != 0)
            PayPdfParts.row(words.t(DoctorPayStrings.stmtStepsToCome), money(s.stepsToComeMinor)),
          if (s.feesToComeMinor != 0)
            PayPdfParts.row(words.t(DoctorPayStrings.stmtFeesToCome), money(s.feesToComeMinor)),
        ],
      ),
    );
    return Uint8List.fromList(await doc.save());
  }

  static pw.TableRow _row(
    StatementLine l,
    StatementLineText t,
    pw.Widget Function(String text, {bool end, PdfStyle style}) cell,
    String Function(int) money,
    String Function(String) day,
  ) => pw.TableRow(
    children: <pw.Widget>[
      cell(day(l.date)),
      cell(t.detail.isEmpty ? t.what : '${t.what} · ${t.detail}'),
      cell(t.collected, end: true),
      cell(t.deductions, end: true),
      cell(t.rate, end: true),
      cell(money(l.amountMinor), end: true),
      cell(money(l.runningMinor), end: true),
    ],
  );
}
