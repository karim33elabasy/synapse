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

  test('blur and gradients are forbidden in a feature', () {
    const String bad =
        "final a = BackdropFilter(filter: f, child: c);\n"
        "final b = ImageFilter.blur(sigmaX: 2);\n"
        "final c = LinearGradient(colors: x);\n"
        "final d = RadialGradient(colors: x);\n"
        "final e = BackdropFilter.grouped(filter: f);";
    final List<String> found = checkSource('d.dart', bad);
    expect(found, <String>[
      'd.dart:1: blur in a feature',
      'd.dart:2: blur in a feature',
      'd.dart:3: gradient in a feature',
      'd.dart:4: gradient in a feature',
      'd.dart:5: blur in a feature',
    ]);
    expect(checkSource('e.dart', 'final g = AppGradients.brand(c);\nAppGlass(child: x);'), isEmpty);
  });

  test('comments are ignored', () {
    expect(checkSource('c.dart', "// Color(0xFF000000) is fine in a comment"), isEmpty);
  });

  test('a Hairline figure is allowed only in the empty-moment files', () {
    const String use =
        "AppEmptyState(figure: HairlineFigureKind.hub, icon: i, title: t);\n"
        "const HairlineHero(kind: HairlineFigureKind.terrain);";
    expect(checkSource('lib/features/patients/presentation/patients_screen.dart', use), <String>[
      'lib/features/patients/presentation/patients_screen.dart:1: Hairline figure outside the empty-moment files',
      'lib/features/patients/presentation/patients_screen.dart:2: Hairline figure outside the empty-moment files',
    ]);
    expect(checkSource('lib/features/automation/presentation/flows/flows_list.dart', use), isEmpty);
  });
}
