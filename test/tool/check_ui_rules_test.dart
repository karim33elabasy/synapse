import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_ui_rules.dart';

void main() {
  test('clean source passes', () {
    const String ok = "final w = AppButton(label: PatientsStrings.save.tr());";
    expect(checkSource('a.dart', ok), isEmpty);
  });

  test('forbidden patterns are reported with file and line', () {
    const String bad =
        "final a = Color(0xFF112233);\n"
        "final b = Text('Hello');\n"
        "final c = EdgeInsets.only(left: 4);\n"
        "final d = Alignment.centerRight;\n"
        "final e = TextStyle(fontSize: 3);\n"
        "final f = Colors.red;";
    final List<String> found = checkSource('b.dart', bad);
    expect(found.length, 6);
    expect(found.first, startsWith('b.dart:1:'));
  });

  test('comments are ignored', () {
    expect(
      checkSource('c.dart', "// Color(0xFF000000) is fine in a comment"),
      isEmpty,
    );
  });
}
