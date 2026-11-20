import 'dart:typed_data';

import 'package:archive/archive.dart';

/// A minimal Excel workbook (`.xlsx`: SpreadsheetML parts in a zip) with one sheet, made with the
/// `archive` package the app already has (specs/015 R8, no new dependency).
///
/// - Strings are written as inline strings (no shared-strings part), numbers as numbers: an `int`
///   in the General format, a `double` as `#,##0.00`.
/// - The header row is bold. `null` leaves the cell empty; any other value is written as its text.
/// - [rtl] lays the sheet out right to left (column A on the right), for Arabic.
///
/// The parts are the ones Excel and LibreOffice need to open a file: `[Content_Types].xml`,
/// `_rels/.rels`, `xl/workbook.xml`, `xl/_rels/workbook.xml.rels`, `xl/styles.xml` and
/// `xl/worksheets/sheet1.xml`.
abstract class XlsxWriter {
  static const String _main = 'http://schemas.openxmlformats.org/spreadsheetml/2006/main';
  static const String _rel = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
  static const String _pkgRel = 'http://schemas.openxmlformats.org/package/2006/relationships';
  static const String _head = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

  /// Style indexes in `styles.xml` (cellXfs).
  static const int _bold = 1;
  static const int _decimal = 2;

  static Uint8List build({
    required String sheetName,
    required List<String> header,
    required List<List<Object?>> rows,
    bool rtl = false,
  }) {
    final Archive zip = Archive()
      ..addFile(ArchiveFile.string('[Content_Types].xml', _contentTypes))
      ..addFile(ArchiveFile.string('_rels/.rels', _rootRels))
      ..addFile(ArchiveFile.string('xl/workbook.xml', _workbook(sheetName)))
      ..addFile(ArchiveFile.string('xl/_rels/workbook.xml.rels', _workbookRels))
      ..addFile(ArchiveFile.string('xl/styles.xml', _styles))
      ..addFile(ArchiveFile.string('xl/worksheets/sheet1.xml', _sheet(header, rows, rtl)));
    return ZipEncoder().encodeBytes(zip);
  }

  /// The column letters of a 0-based index: 0 → A, 25 → Z, 26 → AA.
  static String column(int index) {
    String out = '';
    int n = index + 1;
    while (n > 0) {
      final int r = (n - 1) % 26;
      out = String.fromCharCode(65 + r) + out;
      n = (n - 1) ~/ 26;
    }
    return out;
  }

  /// A sheet name Excel accepts: no `[]:*?/\`, not empty, at most 31 characters.
  static String safeSheetName(String name) {
    final String clean = name.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
    if (clean.isEmpty) {
      return 'Sheet1';
    }
    return clean.length > 31 ? clean.substring(0, 31) : clean;
  }

  /// Text made safe for XML: the five entities escaped, characters XML 1.0 forbids dropped.
  static String escape(String s) {
    final StringBuffer b = StringBuffer();
    for (final int r in s.runes) {
      if (r == 0x26) {
        b.write('&amp;');
      } else if (r == 0x3C) {
        b.write('&lt;');
      } else if (r == 0x3E) {
        b.write('&gt;');
      } else if (r == 0x22) {
        b.write('&quot;');
      } else if (r == 0x27) {
        b.write('&apos;');
      } else if (r == 0x9 ||
          r == 0xA ||
          r == 0xD ||
          (r >= 0x20 && r <= 0xD7FF) ||
          (r >= 0xE000 && r <= 0xFFFD) ||
          r >= 0x10000) {
        b.writeCharCode(r);
      }
    }
    return b.toString();
  }

  static const String _contentTypes =
      '$_head<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/xl/workbook.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
      '<Override PartName="/xl/worksheets/sheet1.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'
      '<Override PartName="/xl/styles.xml" '
      'ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
      '</Types>';

  static const String _rootRels =
      '$_head<Relationships xmlns="$_pkgRel">'
      '<Relationship Id="rId1" Type="$_rel/officeDocument" Target="xl/workbook.xml"/>'
      '</Relationships>';

  static const String _workbookRels =
      '$_head<Relationships xmlns="$_pkgRel">'
      '<Relationship Id="rId1" Type="$_rel/worksheet" Target="worksheets/sheet1.xml"/>'
      '<Relationship Id="rId2" Type="$_rel/styles" Target="styles.xml"/>'
      '</Relationships>';

  static String _workbook(String name) =>
      '$_head<workbook xmlns="$_main" xmlns:r="$_rel">'
      '<sheets><sheet name="${escape(safeSheetName(name))}" sheetId="1" r:id="rId1"/></sheets>'
      '</workbook>';

  static const String _styles =
      '$_head<styleSheet xmlns="$_main">'
      '<fonts count="2"><font><sz val="11"/><name val="Calibri"/></font>'
      '<font><b/><sz val="11"/><name val="Calibri"/></font></fonts>'
      '<fills count="2"><fill><patternFill patternType="none"/></fill>'
      '<fill><patternFill patternType="gray125"/></fill></fills>'
      '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
      '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
      '<cellXfs count="3">'
      '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
      '<xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/>'
      '<xf numFmtId="4" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
      '</cellXfs>'
      '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
      '</styleSheet>';

  static String _sheet(List<String> header, List<List<Object?>> rows, bool rtl) {
    final StringBuffer b = StringBuffer()
      ..write('$_head<worksheet xmlns="$_main" xmlns:r="$_rel">')
      ..write('<sheetViews><sheetView workbookViewId="0"${rtl ? ' rightToLeft="1"' : ''}>')
      ..write('<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>')
      ..write('</sheetView></sheetViews><sheetData>');
    _row(b, 1, header, bold: true);
    for (int i = 0; i < rows.length; i++) {
      _row(b, i + 2, rows[i]);
    }
    b.write('</sheetData></worksheet>');
    return b.toString();
  }

  static void _row(StringBuffer b, int r, List<Object?> cells, {bool bold = false}) {
    b.write('<row r="$r">');
    for (int i = 0; i < cells.length; i++) {
      final Object? v = cells[i];
      if (v == null) {
        continue;
      }
      final String ref = '${column(i)}$r';
      if (v is num && v.isFinite && !bold) {
        final String style = v is double ? ' s="$_decimal"' : '';
        b.write('<c r="$ref"$style><v>$v</v></c>');
      } else {
        final String style = bold ? ' s="$_bold"' : '';
        b.write(
          '<c r="$ref" t="inlineStr"$style><is><t xml:space="preserve">${escape('$v')}</t></is></c>',
        );
      }
    }
    b.write('</row>');
  }
}
