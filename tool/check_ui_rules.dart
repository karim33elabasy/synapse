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

/// Returns "path:line: rule" for every violation in [source].
List<String> checkSource(String path, String source) {
  final List<String> found = <String>[];
  final List<String> lines = source.split('\n');
  for (int i = 0; i < lines.length; i++) {
    final String line = lines[i];
    if (line.trimLeft().startsWith('//')) {
      continue;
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
