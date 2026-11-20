import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/export/xlsx_writer.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// A PDF text style (named so the screen-style rules do not read it as a Flutter one).
typedef ReportPdfStyle = pw.TextStyle;

/// What is printed above a report: the clinic, the report's name, its dates and filters.
class ReportHeading {
  const ReportHeading({
    required this.clinicName,
    required this.title,
    required this.period,
    this.filters = const <String>[],
    this.printedAt = '',
    this.logo,
  });

  final String clinicName;
  final String title;
  final String period;

  /// "Branch: Main", "Doctor: …" lines.
  final List<String> filters;
  final String printedAt;
  final List<int>? logo;
}

/// The report's PDF and Excel file, made from the same [ReportTable] as the screen (FR-024).
abstract class ReportExports {
  /// The rows as the Excel file and the PDF show them: header, rows, then the totals.
  static List<List<Object?>> excelRows(ReportTable t, ReportText text) => <List<Object?>>[
    for (final ReportRow r in t.rows)
      <Object?>[for (int i = 0; i < t.columns.length; i++) text.excel(r.cells[i], t.columns[i])],
    if (t.totals != null)
      <Object?>[
        for (int i = 0; i < t.columns.length; i++) text.excel(t.totals!.cells[i], t.columns[i]),
      ],
  ];

  static Uint8List excel(ReportTable t, ReportText text, {required String sheetName}) =>
      XlsxWriter.build(
        sheetName: sheetName,
        header: <String>[for (final ReportColumn c in t.columns) text.heading(c)],
        rows: excelRows(t, text),
        rtl: text.languageCode == 'ar',
      );

  /// A4, landscape when the table is wide; rows flow over as many pages as they need, the header
  /// row repeated on each.
  static Future<Uint8List> pdf(ReportTable t, ReportText text, ReportHeading h) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = text.languageCode == 'ar';
    final pw.Document doc = pw.Document(theme: fonts.themeFor(text.languageCode));
    final pw.ImageProvider? logo = pdfLogo(h.logo);
    const ReportPdfStyle small = ReportPdfStyle(fontSize: 8);
    const ReportPdfStyle bold = ReportPdfStyle(fontSize: 8, fontWeight: pw.FontWeight.bold);
    pw.Widget cell(Object? v, ReportColumn c, {bool strong = false}) {
      final bool number = c.isNumber || v is ReportNumber;
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(
          text.cell(v, c),
          style: strong ? bold : small,
          textAlign: number ? (ar ? pw.TextAlign.left : pw.TextAlign.right) : null,
          textDirection: number ? pw.TextDirection.ltr : null,
        ),
      );
    }

    pw.TableRow line(List<Object?> cells, {bool strong = false, PdfColor? shade}) => pw.TableRow(
      decoration: shade == null ? null : pw.BoxDecoration(color: shade),
      children: <pw.Widget>[
        for (int i = 0; i < t.columns.length; i++) cell(cells[i], t.columns[i], strong: strong),
      ],
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: t.columns.length > 6 ? PdfPageFormat.a4.landscape : PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        header: (pw.Context _) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            pw.Row(
              children: <pw.Widget>[
                if (logo != null)
                  pw.Container(
                    width: 36,
                    height: 36,
                    margin: const pw.EdgeInsets.symmetric(horizontal: 8),
                    child: pw.Image(logo),
                  ),
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: <pw.Widget>[
                      pw.Text(
                        h.clinicName,
                        style: const ReportPdfStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(h.title, style: const ReportPdfStyle(fontSize: 12)),
                      pw.Text(<String>[h.period, ...h.filters].join(' · '), style: small),
                    ],
                  ),
                ),
              ],
            ),
            pw.Divider(thickness: 0.5),
          ],
        ),
        footer: (pw.Context c) => pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: <pw.Widget>[
            pw.Text(ReportStrings.printedAt.tr(args: <String>[h.printedAt]), style: small),
            pw.Text(
              '${c.pageNumber} / ${c.pagesCount}',
              style: small,
              textDirection: pw.TextDirection.ltr,
            ),
          ],
        ),
        build: (pw.Context _) => <pw.Widget>[
          pw.Table(
            border: const pw.TableBorder(
              horizontalInside: pw.BorderSide(width: 0.3, color: PdfColors.grey400),
            ),
            tableWidth: pw.TableWidth.max,
            columnWidths: <int, pw.TableColumnWidth>{
              for (int i = 0; i < t.columns.length; i++)
                i: pw.FlexColumnWidth(t.columns[i].isNumber ? 1 : 2),
            },
            children: <pw.TableRow>[
              pw.TableRow(
                repeat: true,
                decoration: const pw.BoxDecoration(color: PdfColors.grey200),
                children: <pw.Widget>[
                  for (final ReportColumn c in t.columns)
                    pw.Padding(
                      padding: const pw.EdgeInsets.all(4),
                      child: pw.Text(text.heading(c), style: bold),
                    ),
                ],
              ),
              for (final ReportRow r in t.rows) line(r.cells, strong: r.strong),
              if (t.totals != null) line(t.totals!.cells, strong: true, shade: PdfColors.grey100),
            ],
          ),
          if (t.truncated)
            pw.Padding(
              padding: const pw.EdgeInsets.only(top: 6),
              child: pw.Text(ReportStrings.truncated.tr(), style: small),
            ),
        ],
      ),
    );
    return doc.save();
  }
}
