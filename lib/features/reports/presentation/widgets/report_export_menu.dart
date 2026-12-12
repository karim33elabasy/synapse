import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:synapse/core/strings/report_strings.dart';
import 'package:synapse/core/theme/app_sizes.dart';
import 'package:synapse/core/utils/app_format.dart';
import 'package:synapse/core/widgets/app_button.dart';
import 'package:synapse/core/widgets/app_chip.dart';
import 'package:synapse/core/widgets/app_icons.dart';
import 'package:synapse/core/widgets/app_toast.dart';
import 'package:synapse/features/reports/domain/report_spec.dart';
import 'package:synapse/features/reports/presentation/report_exports.dart';
import 'package:synapse/features/reports/presentation/report_text.dart';

/// Where a report goes: the print dialog, a PDF file or an Excel file. Given by the route (it
/// holds the app's printer), so the page itself knows nothing of files.
class ReportExporter {
  const ReportExporter({
    required this.print,
    required this.saveFile,
    this.logo,
    this.canExport = true,
  });

  /// `reports.export` (review D item 21): PDF and Excel files leave the app; printing stays.
  final bool canExport;

  /// Opens the print dialog; false when printing could not start (or is off for the licence).
  final Future<bool> Function(Uint8List bytes, String name) print;

  /// Asks where to save; false when cancelled.
  final Future<bool> Function(
    Uint8List bytes, {
    required String fileName,
    required String typeLabel,
    required String extension,
    required String mimeType,
  })
  saveFile;

  /// The clinic logo for the PDF, when there is one.
  final Future<List<int>?> Function()? logo;
}

/// Print, PDF and Excel for one report table. All three are made from the table on screen.
class ReportExportMenu extends StatelessWidget {
  const ReportExportMenu({
    required this.exporter,
    required this.table,
    required this.text,
    required this.heading,
    required this.fileName,
    super.key,
  });

  final ReportExporter exporter;
  final ReportTable? table;
  final ReportText text;
  final ReportHeading Function() heading;

  /// Without the extension (`income-2026-11-01-2026-11-20`).
  final String fileName;

  @override
  Widget build(BuildContext context) {
    final String? none = table == null ? ReportStrings.exportWait.tr() : null;
    final String? noFile = exporter.canExport ? none : ReportStrings.exportNotAllowed.tr();
    final bool files = table != null && exporter.canExport;
    return Wrap(
      spacing: AppSizes.s8,
      runSpacing: AppSizes.s8,
      children: <Widget>[
        AppButton(
          key: const ValueKey<String>('report_print'),
          label: ReportStrings.exportPrint.tr(),
          icon: AppIcons.printer,
          variant: AppButtonVariant.secondary,
          help: ReportStrings.exportPrintHelp.tr(),
          disabledReason: none,
          onPressed: table == null ? null : () => _print(context),
        ),
        AppButton(
          key: const ValueKey<String>('report_pdf'),
          label: ReportStrings.exportPdf.tr(),
          icon: AppIcons.download,
          variant: AppButtonVariant.secondary,
          help: ReportStrings.exportPdfHelp.tr(),
          disabledReason: noFile,
          onPressed: files ? () => _pdf(context) : null,
        ),
        AppButton(
          key: const ValueKey<String>('report_excel'),
          label: ReportStrings.exportExcel.tr(),
          icon: AppIcons.download,
          variant: AppButtonVariant.secondary,
          help: ReportStrings.exportExcelHelp.tr(),
          disabledReason: noFile,
          onPressed: files ? () => _excel(context) : null,
        ),
      ],
    );
  }

  Future<Uint8List> _pdfBytes() async {
    final ReportHeading h = heading();
    final List<int>? logo = exporter.logo == null ? null : await exporter.logo!();
    return ReportExports.pdf(
      table!,
      text,
      ReportHeading(
        clinicName: h.clinicName,
        title: h.title,
        period: h.period,
        filters: h.filters,
        printedAt:
            '${AppFormat.date(DateTime.now(), text.languageCode)}, ${AppFormat.time(DateTime.now(), text.languageCode)}',
        logo: logo,
      ),
    );
  }

  Future<void> _print(BuildContext context) async {
    final bool ok = await exporter.print(await _pdfBytes(), fileName);
    if (!ok && context.mounted) {
      AppToast.show(context, message: ReportStrings.exportFailed.tr(), tone: AppTone.warning);
    }
  }

  Future<void> _pdf(BuildContext context) async {
    final bool ok = await exporter.saveFile(
      await _pdfBytes(),
      fileName: '$fileName.pdf',
      typeLabel: 'PDF',
      extension: 'pdf',
      mimeType: 'application/pdf',
    );
    if (ok && context.mounted) {
      AppToast.show(context, message: ReportStrings.exportSaved.tr(), tone: AppTone.success);
    }
  }

  Future<void> _excel(BuildContext context) async {
    final bool ok = await exporter.saveFile(
      ReportExports.excel(table!, text, sheetName: heading().title),
      fileName: '$fileName.xlsx',
      typeLabel: 'Excel',
      extension: 'xlsx',
      mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    if (ok && context.mounted) {
      AppToast.show(context, message: ReportStrings.exportSaved.tr(), tone: AppTone.success);
    }
  }
}
