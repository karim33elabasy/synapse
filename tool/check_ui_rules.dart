// Fails the build when a feature screen breaks the design-system rules
// (docs/DESIGN_SYSTEM.md section 12). Run: dart run tool/check_ui_rules.dart
import 'dart:io';

import 'help_rule.dart';

/// One forbidden pattern and why it is forbidden.
class UiRule {
  const UiRule(this.name, this.pattern);
  final String name;
  final RegExp pattern;
}

final List<UiRule> uiRules = <UiRule>[
  UiRule('raw colour', RegExp(r'\bColor\(\s*0x')),
  UiRule('Colors.* constant', RegExp(r'\bColors\.[a-zA-Z]')),
  UiRule('raw TextStyle', RegExp(r'\bTextStyle\(')),
  UiRule('left/right inset', RegExp(r'EdgeInsets\.(only\(\s*(left|right)\s*:|fromLTRB\()')),
  UiRule('left/right alignment', RegExp(r'Alignment\.(center|top|bottom)(Left|Right)\b')),
  UiRule('literal text in Text()', RegExp('''\\bText\\(\\s*['"]''')),
  // Glass and gradients come only from `AppGlass`, the gradient helpers and the components
  // (specs/020 contracts section 3).
  UiRule(
    'blur in a feature',
    RegExp(r'\b(BackdropFilter\(|BackdropFilter\.grouped\(|ImageFilter\.blur\()'),
  ),
  UiRule('gradient in a feature', RegExp(r'\b(Linear|Radial|Sweep)Gradient\(')),
];

/// The only feature files that may show a Hairline figure: empty moments (empty states, onboarding
/// heroes) and the gallery. Never a screen that shows data (specs/020 FR-036, FR-041).
const List<String> hairlineAllowedFiles = <String>[
  'features/inbox/presentation/widgets/conversation_list.dart',
  'features/automation/presentation/flows/flows_list.dart',
  'features/growth/presentation/funnel_screen.dart',
  'features/reports/presentation/report_page.dart',
  'features/setup/presentation/setup_screen.dart',
  'features/setup/presentation/pages/ready_page.dart',
  'features/dev_gallery/presentation/sections/hairline_sections.dart',
];

final RegExp _hairlineUse = RegExp(
  r'\b(HairlineFigure|HairlineHero)\(|\bfigure:\s*HairlineFigureKind',
);

/// Returns "path:line: rule" for every violation in [source].
List<String> checkSource(String path, String source) {
  final List<String> found = <String>[];
  final List<String> lines = source.split('\n');
  final String normal = path.replaceAll('\\', '/');
  final bool hairlineOk = hairlineAllowedFiles.any(normal.endsWith);
  for (int i = 0; i < lines.length; i++) {
    final String line = lines[i];
    if (line.trimLeft().startsWith('//')) {
      continue;
    }
    if (!hairlineOk && _hairlineUse.hasMatch(line)) {
      found.add('$path:${i + 1}: Hairline figure outside the empty-moment files');
    }
    for (final UiRule rule in uiRules) {
      if (rule.pattern.hasMatch(line)) {
        found.add('$path:${i + 1}: ${rule.name}');
      }
    }
  }
  return found;
}

void main() {
  final Directory dir = Directory('lib/features');
  if (!dir.existsSync()) {
    stdout.writeln('No lib/features yet: nothing to check.');
    return;
  }
  final List<String> problems = <String>[];
  for (final FileSystemEntity f in dir.listSync(recursive: true)) {
    if (f is File && f.path.endsWith('.dart')) {
      final String source = f.readAsStringSync();
      problems.addAll(checkSource(f.path, source));
      if (isDailyScreen(f.path)) {
        problems.addAll(checkHelp(f.path, source));
      }
    }
  }
  if (problems.isEmpty) {
    stdout.writeln('UI rules: OK');
    return;
  }
  stderr.writeln('UI rule violations (see docs/DESIGN_SYSTEM.md section 12):');
  problems.forEach(stderr.writeln);
  exit(1);
}
