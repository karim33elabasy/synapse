import 'dart:typed_data';

import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/strings/doctor_pay_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_lookup.dart';
import 'package:synapse/features/doctor_pay/domain/entities/doctor_money.dart';
import 'package:synapse/features/doctor_pay/domain/rules/pay_math.dart';
import 'package:synapse/features/doctor_pay/presentation/documents/pay_doc_words.dart';
import 'package:synapse/features/doctor_pay/presentation/documents/pay_pdf_parts.dart';
import 'package:synapse/features/doctor_pay/presentation/manager/payout_cubit.dart';
import 'package:synapse/features/doctor_pay/presentation/pay_words.dart';

/// The payout slip (specs/015 US3, FR-019): the payout and/or advance, the withholding and what was
/// paid, with two signature lines. A4 or the 80 mm receipt roll, in Arabic or English.
abstract final class PayoutSlipPdf {
  static Future<Uint8List> build(
    PayoutSaved saved, {
    required PayDocHeader header,
    required String doctorName,
    required String accountName,
    required String paidBy,
    required PayDocWords words,
    required String language,
    required bool a4,
    DateTime? printedAt,
  }) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = language == 'ar';
    final CurrencyCode cur = CurrencyCode.of(header.currency);
    String money(int minor) => payMoney(minor, cur);
    String day(String d) => DateInput.format(PayDay.parse(d));
    final double size = a4 ? 11 : 9;
    pw.Widget row(String label, String value, {bool bold = false}) =>
        PayPdfParts.row(label, value, bold: bold, size: size);
    final DoctorMoney? p = saved.payout;
    final DoctorMoney? a = saved.advance;
    final DoctorMoney first = (p ?? a)!;
    final pw.Document doc = pw.Document(theme: fonts.themeFor(language));
    doc.addPage(
      pw.Page(
        pageFormat: a4 ? PdfPageFormat.a4 : PdfPageFormat.roll80,
        margin: pw.EdgeInsets.all(a4 ? 36 : 10),
        textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (pw.Context _) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          mainAxisSize: pw.MainAxisSize.min,
          children: <pw.Widget>[
            PayPdfParts.header(header, logoSize: a4 ? 48 : 32, nameSize: a4 ? 16 : 12),
            pw.Divider(),
            pw.Text(
              words.t(
                p == null ? DoctorPayStrings.slipAdvanceTitle : DoctorPayStrings.slipDocTitle,
              ),
              style: PdfStyle(fontSize: a4 ? 14 : 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            row(words.t(DoctorPayStrings.slipDoctor), doctorName),
            row(words.t(DoctorPayStrings.slipDate), day(first.paidAt)),
            if (p?.periodTo != null) row(words.t(DoctorPayStrings.slipUpTo), day(p!.periodTo!)),
            row(words.t(DoctorPayStrings.slipFrom), accountName),
            pw.SizedBox(height: 6),
            if (p != null) ...<pw.Widget>[
              row(words.t(DoctorPayStrings.slipGross), money(p.amountMinor)),
              if (p.withholdingMinor > 0)
                row(words.t(DoctorPayStrings.slipWithheld), money(-p.withholdingMinor)),
            ],
            if (a != null) ...<pw.Widget>[
              row(words.t(DoctorPayStrings.slipAdvance), money(a.amountMinor)),
              pw.Text(
                words.t(DoctorPayStrings.slipInstalments, args: <String>['${a.instalments}']),
                style: PdfStyle(fontSize: size - 1),
              ),
            ],
            pw.Divider(),
            row(
              words.t(DoctorPayStrings.slipNet),
              money((p?.netPaidMinor ?? 0) + (a?.amountMinor ?? 0)),
              bold: true,
            ),
            pw.SizedBox(height: a4 ? 40 : 18),
            row(words.t(DoctorPayStrings.slipSignDoctor), '....................'),
            pw.SizedBox(height: a4 ? 24 : 12),
            row(words.t(DoctorPayStrings.slipSignStaff), paidBy),
            pw.SizedBox(height: 8),
            pw.Text(
              intl.DateFormat('yyyy-MM-dd HH:mm').format(printedAt ?? DateTime.now()),
              textDirection: pw.TextDirection.ltr,
              style: const PdfStyle(fontSize: 8),
            ),
          ],
        ),
      ),
    );
    return Uint8List.fromList(await doc.save());
  }
}
