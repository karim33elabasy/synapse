import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an Arabic and English page builds with the embedded fonts', () async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final pw.Document doc = pw.Document(theme: fonts.themeFor('ar'));
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        textDirection: pw.TextDirection.rtl,
        build: (pw.Context _) => pw.Column(
          children: <pw.Widget>[pw.Text('كشف ٣٠٠ جنيه'), pw.Text('Receipt 300 EGP')],
        ),
      ),
    );
    final List<int> bytes = await doc.save();
    expect(bytes.length, greaterThan(1000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
