import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/strings/instalment_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/date_input.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/instalments/domain/instalments.dart';
import 'package:synapse/features/instalments/presentation/instalment_widgets.dart';

/// A PDF text style (named so the screen-style rules do not read it as a Flutter one).
typedef AgreementStyle = pw.TextStyle;

/// The instalment agreement the patient signs (specs/032 §D): the clinic, the patient, the treatment, the
/// agreed total, every instalment with its day and amount and what is paid so far, two signature lines.
abstract class InstalmentAgreementPdf {
  static Future<Uint8List> build(
    InstalmentPlan plan, {
    required String clinicName,
    required String currency,
    required String language,
    required DateTime today,
  }) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = language == 'ar';
    final CurrencyCode cur = CurrencyCode.of(currency);
    String money(int minor) => '${MoneyFormat.amount(Money(minor, cur))} ${cur.code}';
    const AgreementStyle bold = AgreementStyle(fontWeight: pw.FontWeight.bold);
    pw.Widget row(String label, String value, {bool strong = false}) => pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: <pw.Widget>[
        pw.Text(label, style: strong ? bold : null),
        pw.Text(value, textDirection: pw.TextDirection.ltr, style: strong ? bold : null),
      ],
    );
    final pw.Document doc = pw.Document(theme: fonts.themeFor(language));
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        build: (pw.Context _) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: <pw.Widget>[
            pw.Text(
              clinicName,
              style: const AgreementStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
            ),
            pw.Divider(),
            pw.Text(
              InstalmentStrings.pdfTitle.tr(),
              style: const AgreementStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 6),
            row(InstalmentStrings.pdfDate.tr(), DateInput.format(today)),
            row(InstalmentStrings.pdfPatient.tr(), plan.contactName ?? ''),
            if (plan.planTitle != null) row(InstalmentStrings.pdfTreatment.tr(), plan.planTitle!),
            if (plan.invoiceNumber != null)
              row(
                InstalmentStrings.cardOnInvoice.tr(args: <String>['']).trim(),
                plan.invoiceNumber!,
              ),
            row(InstalmentStrings.pdfTotal.tr(), money(plan.totalMinor), strong: true),
            pw.SizedBox(height: 10),
            pw.TableHelper.fromTextArray(
              headerStyle: bold,
              cellAlignment: const pw.Alignment(-1, 0),
              headers: <String>[
                InstalmentStrings.pdfNo.tr(),
                InstalmentStrings.pdfDue.tr(),
                InstalmentStrings.pdfAmount.tr(),
                InstalmentStrings.pdfStatus.tr(),
              ],
              data: <List<String>>[
                for (final InstalmentLine l in plan.lines)
                  <String>[
                    l.instalment.isDown
                        ? InstalmentStrings.editorRowDown.tr()
                        : '${l.instalment.seq}',
                    DateInput.format(l.instalment.dueOn),
                    money(l.instalment.amountMinor),
                    instalmentStateLabel(l.state).tr(),
                  ],
              ],
            ),
            pw.SizedBox(height: 8),
            row(InstalmentStrings.pdfPaid.tr(), money(plan.paidMinor.clamp(0, plan.totalMinor))),
            row(InstalmentStrings.pdfLeft.tr(), money(plan.leftMinor), strong: true),
            pw.SizedBox(height: 14),
            pw.Text(InstalmentStrings.pdfTerms.tr()),
            if ((plan.note ?? '').isNotEmpty)
              pw.Padding(padding: const pw.EdgeInsets.only(top: 6), child: pw.Text(plan.note!)),
            pw.Spacer(),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: <pw.Widget>[
                pw.Text(_signLine(InstalmentStrings.pdfSignPatient.tr())),
                pw.Text(_signLine(InstalmentStrings.pdfSignClinic.tr())),
              ],
            ),
          ],
        ),
      ),
    );
    return Uint8List.fromList(await doc.save());
  }

  static String _signLine(String who) => '$who: ${'_' * 20}';

  /// The line a receipt carries for a patient with a live plan.
  static String? receiptLine(Iterable<InstalmentPlan> plans, String currency) {
    final List<InstalmentPlan> live = plans.where((InstalmentPlan p) => !p.stopped).toList();
    if (live.isEmpty) {
      return null;
    }
    final CurrencyCode cur = CurrencyCode.of(currency);
    final int left = live.fold<int>(0, (int a, InstalmentPlan p) => a + p.leftMinor);
    InstalmentLine? next;
    for (final InstalmentPlan p in live) {
      final InstalmentLine? n = p.next;
      if (n != null && (next == null || n.instalment.dueOn.isBefore(next.instalment.dueOn))) {
        next = n;
      }
    }
    if (left <= 0 || next == null) {
      return InstalmentStrings.receiptDone.tr();
    }
    return InstalmentStrings.receiptLeft.tr(
      args: <String>[
        MoneyFormat.amount(Money(left, cur)),
        MoneyFormat.amount(Money(next.leftMinor, cur)),
        DateInput.format(next.instalment.dueOn),
      ],
    );
  }
}
