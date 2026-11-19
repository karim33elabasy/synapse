import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/strings/staff_strings.dart';

/// A named alias so the screen-style rules do not read PDF styles as Flutter ones.
typedef PasswordSlipStyle = pw.TextStyle;

/// The slip handed to a new member (specs/012 research R10): the clinic name, their sign-in name, the
/// temporary password and "Choose your own password and PIN at first sign-in". Printed through the
/// same printer service as receipts.
abstract class PasswordSlipPdf {
  static Future<Uint8List> build({
    required String clinicName,
    required String memberName,
    required String signInName,
    required String temporaryPassword,
    required String language,
  }) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = language == 'ar';
    final pw.Document doc = pw.Document(theme: fonts.themeFor(language));

    pw.Widget field(String label, String value) => pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 8),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(label, style: const PasswordSlipStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.Text(
            value,
            textDirection: pw.TextDirection.ltr,
            style: const PasswordSlipStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a6,
        margin: const pw.EdgeInsets.all(20),
        textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (pw.Context _) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: <pw.Widget>[
            pw.Text(
              clinicName,
              style: const PasswordSlipStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.Divider(),
            pw.Text(
              StaffStrings.slipHeading.tr(),
              style: const PasswordSlipStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
            ),
            pw.Text(memberName),
            pw.SizedBox(height: 10),
            field(StaffStrings.fieldSignIn.tr(), signInName),
            field(StaffStrings.fieldPassword.tr(), temporaryPassword),
            pw.SizedBox(height: 6),
            pw.Text(StaffStrings.slipFirstSignIn.tr()),
          ],
        ),
      ),
    );
    return Uint8List.fromList(await doc.save());
  }
}
