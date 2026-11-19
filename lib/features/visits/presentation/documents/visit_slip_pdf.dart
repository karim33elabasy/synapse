import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/strings/visit_strings.dart';
import 'package:synapse/features/doctor_day/presentation/widgets/covered_for_label.dart';
import 'package:synapse/features/patients/domain/rules/alert_rules.dart';
import 'package:synapse/features/patients/presentation/widgets/patient_alert_strip.dart';
import 'package:synapse/features/visits/domain/entities/visit_entities.dart';

/// A named alias so the screen-style rules do not read PDF styles as Flutter ones.
typedef SlipStyle = pw.TextStyle;

/// The visit slip (specs/005 FR-024): one page for the doctor, with tick boxes for the doctor's usual
/// services and diagnoses and lines for a tooth number or notes.
abstract class VisitSlipPdf {
  static Future<Uint8List> build(
    VisitSlipEntity s, {
    required String language,
    required bool a4,
  }) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = language == 'ar';
    final pw.Document doc = pw.Document(theme: fonts.themeFor(language));

    pw.Widget box(String label) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 4),
      child: pw.Row(
        children: <pw.Widget>[
          pw.Container(
            width: 10,
            height: 10,
            margin: const pw.EdgeInsets.symmetric(horizontal: 6),
            decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey800)),
          ),
          pw.Expanded(child: pw.Text(label)),
        ],
      ),
    );

    pw.Widget column(String title, List<String> items) => pw.Expanded(
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(title, style: const SlipStyle(fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          for (final String i in items) box(i),
        ],
      ),
    );

    doc.addPage(
      pw.Page(
        pageFormat: a4 ? PdfPageFormat.a4 : PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(28),
        textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (pw.Context _) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: <pw.Widget>[
            pw.Text(
              s.clinicName,
              style: const SlipStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(s.branchName),
            pw.Divider(),
            pw.Text(
              VisitStrings.slipTitle.tr(),
              style: const SlipStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 4),
            pw.Text(<String>[s.patientName, s.patientCode].join(' · ')),
            pw.Text(
              <String>[
                VisitStrings.slipDoctor.tr(),
                coveredForText(s.doctorName, s.coveredForName),
              ].join(': '),
            ),
            if (s.alertKinds.isNotEmpty)
              pw.Text(
                '${VisitStrings.slipAlerts.tr()}: ${AlertStrip.of(alertKinds: s.alertKinds, canSeeDetails: false).kinds.map(alertKindLabel).join(' · ')}',
                style: const SlipStyle(fontWeight: pw.FontWeight.bold),
              ),
            pw.Text(
              '${intl.DateFormat('yyyy-MM-dd HH:mm').format(s.at)}'
              '${s.ticketNo.isEmpty ? '' : ' · ${VisitStrings.slipTicket.tr()} ${s.ticketNo}'}',
              textDirection: pw.TextDirection.ltr,
            ),
            pw.SizedBox(height: 10),
            pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                column(VisitStrings.slipServices.tr(), s.services),
                pw.SizedBox(width: 12),
                column(VisitStrings.slipDiagnoses.tr(), s.diagnoses),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.Text(
              VisitStrings.slipNotes.tr(),
              style: const SlipStyle(fontWeight: pw.FontWeight.bold),
            ),
            for (int i = 0; i < 4; i++)
              pw.Container(
                height: 22,
                decoration: const pw.BoxDecoration(
                  border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey500)),
                ),
              ),
          ],
        ),
      ),
    );
    return Uint8List.fromList(await doc.save());
  }
}
