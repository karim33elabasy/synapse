import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/permission.dart';
import 'package:synapse/core/auth/domain/entities/permission_catalogue.dart';
import 'package:synapse/features/roles/presentation/widgets/permission_group_section.dart';

import '../../helpers/pump_app.dart';

/// Review D item 21: `supabase/tests/fixtures/permissions.json` is the single permissions matrix. These tests fail
/// when a key is missing from the matrix, has no decision for a preset role, is missing from the role editor
/// (the picker), from one of the five language files, or when code grants access by a role key.
/// `supabase/tests/permission_matrix.test.sql` checks the same file against the server.
void main() {
  final Map<String, dynamic> m =
      jsonDecode(File('supabase/tests/fixtures/permissions.json').readAsStringSync())
          as Map<String, dynamic>;
  final List<String> presets = (m['presets'] as List<dynamic>).cast<String>();
  final Map<String, dynamic> keys = m['keys'] as Map<String, dynamic>;
  Map<String, dynamic> entry(String k) => keys[k] as Map<String, dynamic>;

  test('the catalogue holds exactly the matrix keys, with the same group, needs and flags', () {
    expect(PermissionCatalogue.all.map((PermissionDef d) => d.key).toSet(), keys.keys.toSet());
    for (final PermissionDef d in PermissionCatalogue.all) {
      final Map<String, dynamic> e = entry(d.key);
      expect(d.group.name, e['group'], reason: '${d.key}: group');
      expect(
        d.requires.toSet(),
        (e['requires'] as List<dynamic>).cast<String>().toSet(),
        reason: '${d.key}: requires',
      );
      expect(d.isSensitive, e['sensitive'], reason: '${d.key}: sensitive');
      expect(d.isOwnerOnly, e['owner_only'], reason: '${d.key}: owner only');
    }
  });

  test('every key is a Permission the app can check', () {
    expect(Permission.values.map((Permission p) => p.value).toSet(), keys.keys.toSet());
  });

  test('the licence read-only set is the matrix "writes" keys', () {
    expect(Permission.writes.map((Permission p) => p.value).toSet(), <String>{
      for (final MapEntry<String, dynamic> e in keys.entries)
        if ((e.value as Map<String, dynamic>)['writes'] == true) e.key,
    });
  });

  test('every key decides every preset role, true or false', () {
    for (final MapEntry<String, dynamic> e in keys.entries) {
      final Map<String, dynamic> p =
          (e.value as Map<String, dynamic>)['presets'] as Map<String, dynamic>;
      expect(p.keys.toSet(), presets.toSet(), reason: '${e.key} is missing a preset decision');
      for (final String r in presets) {
        expect(p[r], isA<bool>(), reason: '${e.key} / $r');
      }
    }
  });

  test('the owner holds every key; owner-only keys belong to no other preset', () {
    for (final MapEntry<String, dynamic> e in keys.entries) {
      final Map<String, dynamic> v = e.value as Map<String, dynamic>;
      final Map<String, dynamic> p = v['presets'] as Map<String, dynamic>;
      expect(p['owner'], isTrue, reason: e.key);
      if (v['owner_only'] == true) {
        for (final String r in presets.where((String r) => r != 'owner')) {
          expect(p[r], isFalse, reason: '${e.key} is owner-only but $r holds it');
        }
      }
    }
  });

  test('each preset can be saved: no key without the keys it needs', () {
    for (final String r in presets) {
      final Set<String> held = <String>{
        for (final MapEntry<String, dynamic> e in keys.entries)
          if (((e.value as Map<String, dynamic>)['presets'] as Map<String, dynamic>)[r] == true)
            e.key,
      };
      expect(PermissionCatalogue.validate(held), isNull, reason: r);
    }
  });

  test('a key without a server check says why', () {
    for (final MapEntry<String, dynamic> e in keys.entries) {
      final Map<String, dynamic> v = e.value as Map<String, dynamic>;
      if (v['server_checked'] != true && e.key != 'devices.manage') {
        expect((v['client_only_reason'] as String?) ?? '', isNotEmpty, reason: e.key);
      }
    }
  });

  test('every key, group and preset name is in all five language files', () {
    Object? at(Map<String, dynamic> j, String path) {
      Object? node = j;
      for (final String part in path.split('.')) {
        if (node is! Map<String, dynamic>) {
          return null;
        }
        node = node[part];
      }
      return node;
    }

    for (final String f in <String>['en', 'ar', 'ar-EG', 'ar-EG-male', 'ar-SA']) {
      final Map<String, dynamic> j =
          jsonDecode(File('assets/translations/$f.json').readAsStringSync())
              as Map<String, dynamic>;
      for (final String k in keys.keys) {
        for (final String leaf in <String>['title', 'hint']) {
          final Object? v = at(j, 'permissions.$k.$leaf');
          expect(v is String && v.isNotEmpty, isTrue, reason: '$f: permissions.$k.$leaf');
        }
      }
      for (final PermissionGroup g in PermissionGroup.values) {
        expect(
          at(j, 'permission_groups.${permissionGroupKey(g)}'),
          isA<String>(),
          reason: '$f: group ${g.name}',
        );
      }
      for (final String r in presets) {
        expect(at(j, 'permissions.role_names.$r'), isA<String>(), reason: '$f: preset $r');
      }
    }
  });

  testWidgets('the role editor offers every key under its group', (WidgetTester tester) async {
    await setSurface(tester, const Size(900, 4000));
    for (final PermissionGroup g in PermissionGroup.values) {
      await pumpComponent(
        tester,
        SingleChildScrollView(
          child: PermissionGroupSection(group: g, selected: const <String>{}, onToggle: (_, _) {}),
        ),
      );
      await tester.tap(find.byKey(ValueKey<String>('group_${permissionGroupKey(g)}')));
      await tester.pumpAndSettle();
      for (final PermissionDef d in PermissionCatalogue.all.where(
        (PermissionDef d) => d.group == g,
      )) {
        expect(find.byKey(ValueKey<String>('perm_${d.key}')), findsOneWidget, reason: d.key);
      }
    }
  });

  // Access is a permission key, never a role key (constitution IV, 1.6.0). These places still test
  // `RoleKey.owner` (names, limits that are not permissions yet, owner-only menus); the list only shrinks.
  test('no new role-key shortcut (ratchet)', () {
    const Map<String, int> allowed = <String, int>{
      'lib/core/auth/role_names.dart': 1, // the role's name
      'lib/features/settings/presentation/widgets/staff_forms.dart':
          2, // the role's name and picker
      'lib/features/settings/presentation/widgets/add_member_sheet.dart':
          1, // presets every clinic has
      'lib/core/router/automation_routes.dart': 1,
      'lib/features/call_items/domain/call_items_usecases.dart': 1,
      'lib/features/doctor_day/presentation/absence_actions.dart': 1,
      'lib/features/expenses/domain/rules/expense_rules.dart': 1,
      'lib/features/guide/presentation/next_steps_host.dart': 1,
      'lib/features/sign_in/presentation/manager/sign_in_cubit.dart': 1,
      'lib/features/tasks/presentation/widgets/task_sheet.dart': 1,
    };
    final Map<String, int> found = <String, int>{};
    for (final File f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) {
        continue;
      }
      final int n = 'RoleKey.owner'.allMatches(f.readAsStringSync()).length;
      if (n > 0) {
        found[f.path.replaceAll(r'\', '/')] = n;
      }
    }
    for (final MapEntry<String, int> e in found.entries) {
      expect(
        e.value,
        lessThanOrEqualTo(allowed[e.key] ?? 0),
        reason: '${e.key}: test a permission key instead of RoleKey.owner',
      );
    }
  });
}
