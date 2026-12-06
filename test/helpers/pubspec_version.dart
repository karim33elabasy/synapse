import 'dart:io';

/// `version: X.Y.Z+N` in pubspec.yaml, the one place a release changes: `(name: 'X.Y.Z', build: 'N')`.
({String name, String build}) pubspecVersion() {
  final RegExpMatch? m = RegExp(
    r'^version:\s*(\d+\.\d+\.\d+)\+?(\d*)\s*$',
    multiLine: true,
  ).firstMatch(File('pubspec.yaml').readAsStringSync());
  if (m == null) {
    throw StateError('pubspec.yaml has no version: X.Y.Z+N line');
  }
  return (name: m.group(1)!, build: m.group(2)!);
}
