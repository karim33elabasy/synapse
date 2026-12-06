import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/config/app_env.dart';
import 'package:synapse/core/config/app_version.dart';

import '../../helpers/pubspec_version.dart';

/// `version:` in pubspec.yaml is the only place a release changes (docs/release-builds.md). These checks fail when a
/// hand-written copy of the version comes back.
void main() {
  final ({String name, String build}) spec = pubspecVersion();
  final RegExp quoted = RegExp('[\'"]${RegExp.escape(spec.name)}[\'"]');

  String read(String path) => File(path).readAsStringSync();

  test('pubspec.yaml has version: X.Y.Z+N with a build number', () {
    expect(spec.name, matches(RegExp(r'^\d+\.\d+\.\d+$')));
    expect(spec.build, matches(RegExp(r'^\d+$')), reason: 'raise the number after + every release');
  });

  test('the app uses the build\'s version everywhere (tests: pubspec.yaml\'s)', () {
    expect(AppVersion.current, spec.name);
    expect(AppVersion.build, spec.build);
    expect(AppEnv.appVersion, AppVersion.current);
    expect(AppEnv.requestHeaders['x-synapse-version'], AppVersion.current);
  });

  test('no Dart file under lib/ writes the version down', () {
    final List<String> found = <String>[];
    for (final FileSystemEntity f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) {
        continue;
      }
      final String src = f.readAsStringSync();
      if (src.contains("fromEnvironment('APP_VERSION'") || quoted.hasMatch(src)) {
        found.add(f.path);
      }
    }
    expect(found, isEmpty, reason: 'read AppVersion.current instead');
  });

  test('the installer has no default version', () {
    expect(read('windows/installer/synapse.iss'), isNot(contains('#define AppVersion')));
  });

  test('the Store package version is not written in pubspec.yaml', () {
    expect(read('pubspec.yaml'), isNot(matches(RegExp(r'^\s*msix_version:', multiLine: true))));
  });

  test('both workflows take the installer and Store versions from pubspec.yaml', () {
    for (final String path in <String>[
      '.github/workflows/build.yml',
      '.github/workflows/release.yml',
    ]) {
      final String wf = read(path);
      expect(wf, contains('/DAppVersion='), reason: path);
      expect(wf, contains('msix:create'), reason: path);
      expect(wf, matches(RegExp(r'msix:create[^\n]*(\n[^\n]*)?--version')), reason: path);
      expect(wf, contains('pubspec.yaml'), reason: path);
      expect(wf, isNot(contains('APP_VERSION')), reason: path);
      expect(wf, isNot(contains('"${spec.name}')), reason: path);
    }
  });

  test('tests and the release notes do not copy the version', () {
    expect(quoted.hasMatch(read('test/features/settings/this_pc_test.dart')), isFalse);
    final String doc = read('docs/release-builds.md');
    expect(doc, isNot(contains('APP_VERSION')));
    expect(doc, isNot(contains('msix_version')));
    expect(doc, isNot(contains('${spec.name}+${spec.build}')));
  });

  test('a build without a readable version stays 0.0.0-shaped, never a made-up one', () {
    final String before = AppVersion.current;
    AppVersion.debugSet('not a version');
    expect(AppVersion.current, before);
  });
}
