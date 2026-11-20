import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/export/xlsx_writer.dart';

/// The Excel writer (specs/015 T038): the file is a zip with the parts Excel and LibreOffice need,
/// and every cell written comes back as it went in.
void main() {
  Map<String, String> parts(Uint8List bytes) {
    final Archive a = ZipDecoder().decodeBytes(bytes);
    return <String, String>{
      for (final ArchiveFile f in a.files)
        if (f.isFile) f.name: utf8.decode(f.content as List<int>),
    };
  }

  /// The cells of sheet1 as `ref → (type, value, style)`.
  Map<String, ({String? type, String value, String? style})> cells(String sheet) {
    final RegExp c = RegExp(
      r'<c r="([A-Z]+[0-9]+)"(?: s="(\d+)")?(?: t="(\w+)")?(?: s="(\d+)")?>(?:<v>([^<]*)</v>|<is><t[^>]*>([^<]*)</t></is>)</c>',
    );
    return <String, ({String? type, String value, String? style})>{
      for (final RegExpMatch m in c.allMatches(sheet))
        m.group(1)!: (
          type: m.group(3),
          value: m.group(5) ?? m.group(6)!,
          style: m.group(2) ?? m.group(4),
        ),
    };
  }

  test('the workbook has every part a spreadsheet program needs', () {
    final Uint8List bytes = XlsxWriter.build(
      sheetName: 'Income',
      header: <String>['Day', 'Amount'],
      rows: <List<Object?>>[
        <Object?>['2026-11-20', 1450],
      ],
    );
    expect(bytes.sublist(0, 2), <int>[0x50, 0x4B], reason: 'a zip starts with PK');
    final Map<String, String> p = parts(bytes);
    expect(
      p.keys.toSet(),
      containsAll(<String>[
        '[Content_Types].xml',
        '_rels/.rels',
        'xl/workbook.xml',
        'xl/_rels/workbook.xml.rels',
        'xl/styles.xml',
        'xl/worksheets/sheet1.xml',
      ]),
    );
    expect(p['xl/workbook.xml'], contains('<sheet name="Income" sheetId="1" r:id="rId1"/>'));
    expect(p['[Content_Types].xml'], contains('/xl/worksheets/sheet1.xml'));
    expect(p['xl/worksheets/sheet1.xml'], isNot(contains('rightToLeft')));
  });

  test('strings and numbers round-trip; the header is bold; empty cells are left out', () {
    final Uint8List bytes = XlsxWriter.build(
      sheetName: 'الدخل',
      header: <String>['اليوم', 'المبلغ', 'عدد'],
      rows: <List<Object?>>[
        <Object?>['السبت <نقدي> & "كارت"', 1450.5, 3],
        <Object?>[null, -200.25, 0],
        <Object?>['Total', 1250.25, 3],
      ],
      rtl: true,
    );
    final String sheet = parts(bytes)['xl/worksheets/sheet1.xml']!;
    expect(sheet, contains('rightToLeft="1"'));
    final Map<String, ({String? type, String value, String? style})> c = cells(sheet);
    expect(c['A1']!.value, 'اليوم');
    expect(c['A1']!.style, '1');
    expect(c['C1']!.value, 'عدد');
    expect(c['A2']!.type, 'inlineStr');
    expect(c['A2']!.value, 'السبت &lt;نقدي&gt; &amp; &quot;كارت&quot;');
    expect(double.parse(c['B2']!.value), 1450.5);
    expect(c['B2']!.style, '2');
    expect(int.parse(c['C2']!.value), 3);
    expect(c['C2']!.type, isNull);
    expect(c.containsKey('A3'), isFalse);
    expect(double.parse(c['B3']!.value), -200.25);
    expect(c['A4']!.value, 'Total');
    expect(parts(bytes)['xl/workbook.xml'], contains('name="الدخل"'));
  });

  test('column letters, sheet names and XML-forbidden characters', () {
    expect(XlsxWriter.column(0), 'A');
    expect(XlsxWriter.column(25), 'Z');
    expect(XlsxWriter.column(26), 'AA');
    expect(XlsxWriter.column(701), 'ZZ');
    expect(XlsxWriter.column(702), 'AAA');
    expect(XlsxWriter.safeSheetName('a/b:c'), 'a b c');
    expect(XlsxWriter.safeSheetName(''), 'Sheet1');
    expect(XlsxWriter.safeSheetName('x' * 40).length, 31);
    expect(XlsxWriter.escape('a\u0001b'), 'ab');
  });
}
