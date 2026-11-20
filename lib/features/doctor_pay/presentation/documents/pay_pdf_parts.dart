import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/features/doctor_pay/domain/doctor_pay_lookup.dart';

/// A PDF text style (named so the screen-style rules do not read it as a Flutter one).
typedef PdfStyle = pw.TextStyle;

/// The parts every doctor pay document shares: the clinic header and a label-value row.
abstract final class PayPdfParts {
  static pw.Widget header(PayDocHeader h, {double logoSize = 48, double nameSize = 16}) {
    final pw.ImageProvider? logo = pdfLogo(h.logo);
    return pw.Row(
      children: <pw.Widget>[
        if (logo != null)
          pw.Container(
            width: logoSize,
            height: logoSize,
            margin: const pw.EdgeInsets.symmetric(horizontal: 8),
            child: pw.Image(logo),
          ),
        pw.Expanded(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: <pw.Widget>[
              pw.Text(
                h.clinicName,
                style: PdfStyle(fontSize: nameSize, fontWeight: pw.FontWeight.bold),
              ),
              if (h.branchName.isNotEmpty) pw.Text(h.branchName),
            ],
          ),
        ),
      ],
    );
  }

  static pw.Widget row(String label, String value, {bool bold = false, double? size}) => pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: <pw.Widget>[
      pw.Flexible(
        child: pw.Text(
          label,
          style: PdfStyle(fontWeight: bold ? pw.FontWeight.bold : null, fontSize: size),
        ),
      ),
      pw.SizedBox(width: 8),
      pw.Text(
        value,
        textDirection: pw.TextDirection.ltr,
        style: PdfStyle(fontWeight: bold ? pw.FontWeight.bold : null, fontSize: size),
      ),
    ],
  );
}
