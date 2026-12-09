import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/strings/vendor_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/vendors/domain/vendor_entities.dart';
import 'package:synapse/features/vendors/domain/vendor_statement.dart';
import 'package:synapse/features/vendors/presentation/vendor_words.dart';

/// A PDF text style (named so the screen-style rules do not read it as a Flutter one).
typedef _PdfStyle = pw.TextStyle;

/// A vendor's statement as an A4 PDF in the screen's language: the clinic's name and logo, the vendor,
/// every bill and payment oldest first with the balance after each, and what the clinic owes at the end.
/// The same lines and totals as the screen.
abstract final class VendorStatementPdf {
  static Future<Uint8List> build(
    VendorStatement s, {
    required Vendor vendor,
    required String clinicName,
    required String branchName,
    required String currency,
    required String language,
    List<int>? logo,
    DateTime? printedAt,
  }) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = language != 'en';
    final CurrencyCode cur = CurrencyCode.of(currency);
    String money(int minor) => minor == 0 ? '' : MoneyFormat.amount(Money(minor, cur));
    const pw.TextStyle small = _PdfStyle(fontSize: 8);
    const pw.TextStyle bold = _PdfStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
    pw.Widget cell(String text, {bool end = false, pw.TextStyle? style}) => pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 2),
      child: pw.Text(
        text,
        style: style ?? small,
        textAlign: end ? pw.TextAlign.right : null,
        textDirection: end ? pw.TextDirection.ltr : null,
      ),
    );
    pw.Widget total(String label, int minor, {bool strong = false}) => pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: <pw.Widget>[
        pw.Text(
          label,
          style: _PdfStyle(fontSize: 10, fontWeight: strong ? pw.FontWeight.bold : null),
        ),
        pw.Text(
          '${MoneyFormat.amount(Money(minor, cur))} ${cur.code}',
          textDirection: pw.TextDirection.ltr,
          style: _PdfStyle(fontSize: 10, fontWeight: strong ? pw.FontWeight.bold : null),
        ),
      ],
    );
    final pw.ImageProvider? image = pdfLogo(logo);
    final List<String> heads = <String>[
      VendorStrings.colDate.tr(),
      VendorStrings.colWhat.tr(),
      VendorStrings.colBilled.tr(),
      VendorStrings.colPaid.tr(),
      VendorStrings.colBalance.tr(),
    ];
    final String contact = <String>[
      VendorWords.kind(vendor.kind),
      if (vendor.phone.isNotEmpty) vendor.phone,
      if (vendor.phone2.isNotEmpty) vendor.phone2,
      if (vendor.taxNo.isNotEmpty) vendor.taxNo,
    ].join(' · ');
    final pw.Document doc = pw.Document(theme: fonts.themeFor(ar ? 'ar' : 'en'));
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        header: (pw.Context c) => c.pageNumber == 1
            ? pw.Row(
                children: <pw.Widget>[
                  if (image != null)
                    pw.Container(
                      width: 48,
                      height: 48,
                      margin: const pw.EdgeInsets.symmetric(horizontal: 8),
                      child: pw.Image(image),
                    ),
                  pw.Expanded(
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: <pw.Widget>[
                        pw.Text(
                          clinicName,
                          style: const _PdfStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                        ),
                        if (branchName.isNotEmpty) pw.Text(branchName),
                      ],
                    ),
                  ),
                ],
              )
            : pw.Text(vendor.name, style: small),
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
            VendorStrings.pdfTitle.tr(args: <String>[vendor.name]),
            style: const _PdfStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.Text(contact, style: const _PdfStyle(fontSize: 9)),
          pw.SizedBox(height: 8),
          pw.Table(
            border: pw.TableBorder.all(width: 0.3, color: PdfColors.grey600),
            columnWidths: const <int, pw.TableColumnWidth>{
              0: pw.FlexColumnWidth(1.2),
              1: pw.FlexColumnWidth(4),
              2: pw.FlexColumnWidth(1.5),
              3: pw.FlexColumnWidth(1.5),
              4: pw.FlexColumnWidth(1.5),
            },
            children: <pw.TableRow>[
              pw.TableRow(
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: <pw.Widget>[for (final String h in heads) cell(h, style: bold)],
              ),
              for (final VendorEntry e in s.entries)
                pw.TableRow(
                  children: <pw.Widget>[
                    cell(VendorWords.day(e.day)),
                    cell(
                      <String>[
                        VendorWords.entryKey(e.kind).tr(),
                        if (VendorWords.detail(e).isNotEmpty) VendorWords.detail(e),
                      ].join(' · '),
                    ),
                    cell(money(e.billedMinor), end: true),
                    cell(money(e.paidMinor), end: true),
                    cell(e.isSpot ? '' : MoneyFormat.amount(Money(e.balanceMinor, cur)), end: true),
                  ],
                ),
            ],
          ),
          pw.SizedBox(height: 10),
          total(VendorStrings.oneBilled.tr(), s.totals.billedMinor),
          total(VendorStrings.onePaid.tr(), s.totals.paidMinor),
          if (s.totals.boughtMinor != 0) total(VendorStrings.oneBought.tr(), s.totals.boughtMinor),
          pw.Divider(),
          total(VendorStrings.pdfBalance.tr(), s.totals.owedMinor, strong: true),
        ],
      ),
    );
    return Uint8List.fromList(await doc.save());
  }
}
