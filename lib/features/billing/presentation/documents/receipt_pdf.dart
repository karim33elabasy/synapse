import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:intl/intl.dart' as intl;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:synapse/core/db/practice_sandbox.dart';
import 'package:synapse/core/documents/document_fonts.dart';
import 'package:synapse/core/strings/billing_strings.dart';
import 'package:synapse/core/strings/setup_strings.dart';
import 'package:synapse/core/utils/currency_code.dart';
import 'package:synapse/core/utils/money.dart';
import 'package:synapse/core/utils/money_format.dart';
import 'package:synapse/features/billing/domain/entities/billing_entities.dart';
import 'package:synapse/features/billing/presentation/method_label.dart';

/// A PDF text style (named so the screen-style rules do not read it as a Flutter one).
typedef PdfStyle = pw.TextStyle;

/// Builds the receipt PDF (specs/005 ui-contract "Documents"): A5 or A4 as the clinic chose, in the
/// screen's language, right to left for Arabic. [copy] adds the "Copy" mark used on reprints.
abstract class ReceiptPdf {
  static Future<Uint8List> build(
    ReceiptEntity r, {
    required String language,
    bool copy = false,
    String? instalmentNote,
  }) async {
    final DocumentFonts fonts = await DocumentFonts.load();
    final bool ar = language == 'ar';
    final PdfPageFormat format = r.settings.paperA4 ? PdfPageFormat.a4 : PdfPageFormat.a5;
    final CurrencyCode cur = CurrencyCode.of(r.currency);
    String money(int minor) => '${MoneyFormat.amount(Money(minor, cur))} ${cur.code}';
    final pw.Document doc = pw.Document(theme: fonts.themeFor(language));
    final pw.ImageProvider? logo = pdfLogo(r.logo);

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

    final String title = r.isRefund
        ? BillingStrings.receiptRefundTitle.tr()
        : r.isDepositOnly
        ? BillingStrings.receiptDepositTitle.tr()
        : BillingStrings.receiptTitle.tr();
    final String header = ar ? r.settings.headerAr : r.settings.headerEn;
    final String footer = ar ? r.settings.footerAr : r.settings.footerEn;
    final String? address = ar ? r.addressAr : r.addressEn;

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
                      if ((address ?? '').isNotEmpty) pw.Text(address!),
                      if ((r.phone ?? '').isNotEmpty)
                        pw.Text(r.phone!, textDirection: pw.TextDirection.ltr),
                    ],
                  ),
                ),
                if (copy)
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: pw.BoxDecoration(border: pw.Border.all(color: PdfColors.grey700)),
                    child: pw.Text(BillingStrings.receiptCopy.tr()),
                  ),
                if (PracticeSandbox.active.value)
                  pw.Container(
                    padding: const pw.EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: pw.BoxDecoration(
                      border: pw.Border.all(color: PdfColors.orange800, width: 2),
                    ),
                    child: pw.Text(
                      SetupStrings.practiceReceipt.tr(),
                      style: const PdfStyle(
                        fontWeight: pw.FontWeight.bold,
                        color: PdfColors.orange800,
                      ),
                    ),
                  ),
              ],
            ),
            if (header.isNotEmpty)
              pw.Padding(padding: const pw.EdgeInsets.only(top: 6), child: pw.Text(header)),
            pw.Divider(),
            pw.Text(title, style: const PdfStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
            pw.SizedBox(height: 4),
            row(BillingStrings.receiptNo.tr(), r.receiptNo),
            row(
              BillingStrings.receiptDate.tr(),
              intl.DateFormat('yyyy-MM-dd HH:mm').format(r.issuedAt.toLocal()),
            ),
            row(BillingStrings.receiptPatient.tr(), '${r.patientName} · ${r.patientCode}'),
            pw.SizedBox(height: 8),
            if (r.lines.isNotEmpty) ...<pw.Widget>[
              pw.TableHelper.fromTextArray(
                headerStyle: const PdfStyle(fontWeight: pw.FontWeight.bold),
                cellAlignment: const pw.Alignment(-1, 0),
                headers: <String>[
                  BillingStrings.receiptItem.tr(),
                  BillingStrings.colQty.tr(),
                  BillingStrings.colPrice.tr(),
                  BillingStrings.receiptDiscount.tr(),
                  BillingStrings.total.tr(),
                ],
                data: <List<String>>[
                  for (final ReceiptLine l in r.lines)
                    <String>[
                      l.site == null ? l.description : '${l.description} (${l.site})',
                      '${l.qty}',
                      r.settings.showListPrice && l.listMinor != null && l.listMinor != l.unitMinor
                          ? '${MoneyFormat.amount(Money(l.unitMinor, cur))} (${BillingStrings.receiptListPrice.tr(args: <String>[MoneyFormat.amount(Money(l.listMinor!, cur))])})'
                          : MoneyFormat.amount(Money(l.unitMinor, cur)),
                      l.discountMinor == 0 ? '' : MoneyFormat.amount(Money(l.discountMinor, cur)),
                      MoneyFormat.amount(Money(l.totalMinor, cur)),
                    ],
                ],
              ),
              pw.SizedBox(height: 6),
              row(BillingStrings.subtotal.tr(), money(r.subtotalMinor)),
              if (r.lineDiscountMinor + r.invoiceDiscountMinor > 0)
                row(
                  '${BillingStrings.receiptDiscount.tr()}${(r.invoiceDiscountReason ?? '').isEmpty ? '' : ' (${r.invoiceDiscountReason})'}',
                  '-${money(r.lineDiscountMinor + r.invoiceDiscountMinor)}',
                ),
              row(BillingStrings.total.tr(), money(r.totalMinor), bold: true),
              pw.SizedBox(height: 6),
            ],
            if (r.earlierBills.isNotEmpty) ...<pw.Widget>[
              pw.Text(
                BillingStrings.receiptEarlierBills.tr(),
                style: const PdfStyle(fontWeight: pw.FontWeight.bold),
              ),
              for (final ReceiptEarlierBill b in r.earlierBills)
                row(
                  '${b.number} · ${intl.DateFormat('yyyy-MM-dd').format(b.issuedAt.toLocal())}',
                  money(b.paidMinor),
                ),
              pw.SizedBox(height: 6),
            ],
            for (final ReceiptPayment p in r.payments)
              row(
                '${p.kind == PaymentKind.refund
                    ? BillingStrings.kindRefund.tr()
                    : p.kind == PaymentKind.deposit
                    ? BillingStrings.kindDeposit.tr()
                    : BillingStrings.receiptPaid.tr()}'
                '${p.method == null ? '' : ' · ${methodLabel(p.method!, language)}'}'
                '${(p.reference ?? '').isEmpty ? '' : ' · ${p.reference}'}',
                money(p.amountMinor),
                bold: true,
              ),
            if (r.settings.showBalance)
              row(BillingStrings.receiptBalance.tr(), money(r.balanceMinor)),
            // specs/032 §D: what is left of the patient's instalment plan.
            if (instalmentNote != null)
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 4),
                child: pw.Text(
                  instalmentNote,
                  style: const PdfStyle(fontWeight: pw.FontWeight.bold),
                ),
              ),
            pw.Spacer(),
            row(BillingStrings.receiptReceivedBy.tr(), r.receivedBy),
            if (footer.isNotEmpty)
              pw.Padding(padding: const pw.EdgeInsets.only(top: 6), child: pw.Text(footer)),
          ],
        ),
      ),
    );
    return Uint8List.fromList(await doc.save());
  }
}
