import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/auth/domain/entities/effective_permissions.dart';
import 'package:synapse/features/settings/presentation/widgets/member_permissions_editor.dart';

/// specs/031 A: the same rule as `public.effective_permissions()` (pgTAP 031_member_overrides).
void main() {
  const Set<String> recep = <String>{
    'patients.view',
    'patients.edit',
    'patients.files',
    'billing.collect',
    'billing.void',
  };
  const PermissionOverride allow = PermissionOverride.allow;
  const PermissionOverride deny = PermissionOverride.deny;

  Set<String> eff(Map<String, PermissionOverride> o, {String? key = 'receptionist'}) =>
      EffectivePermissions.of(role: recep, roleKey: key, overrides: o);

  test('allow adds, deny removes, deny beats the role', () {
    expect(eff(<String, PermissionOverride>{'reports.view': allow}), contains('reports.view'));
    expect(
      eff(<String, PermissionOverride>{'patients.files': deny}),
      isNot(contains('patients.files')),
    );
    expect(eff(const <String, PermissionOverride>{}), recep);
  });

  test(
    'a denied requirement takes its dependants; owner-only and unknown keys are never allowed',
    () {
      final Set<String> e = eff(<String, PermissionOverride>{
        'billing.collect': deny,
        'reports.money_ads': allow,
        'made.up': allow,
      });
      expect(e, isNot(contains('billing.void')));
      expect(e, isNot(contains('reports.money_ads')));
      expect(e, isNot(contains('made.up')));
      expect(eff(<String, PermissionOverride>{'patients.view': deny}), <String>{
        'billing.collect',
        'billing.void',
      });
    },
  );

  test('the owner role ignores overrides', () {
    expect(
      eff(<String, PermissionOverride>{'patients.view': deny}, key: 'owner'),
      contains('patients.view'),
    );
  });

  test('parse, clean and the "differs in n" count', () {
    final Map<String, PermissionOverride> o = EffectivePermissions.parse(
      '{"reports.view":"allow","patients.edit":"deny","billing.void":"inherit","x":7}',
    );
    expect(o, <String, PermissionOverride>{'reports.view': allow, 'patients.edit': deny});
    expect(EffectivePermissions.parse('not json'), isEmpty);
    expect(
      EffectivePermissions.clean(recep, <String, PermissionOverride>{
        'patients.view': allow,
        'reports.view': deny,
        'billing.void': deny,
      }),
      <String, PermissionOverride>{'billing.void': deny},
    );
    expect(EffectivePermissions.differences(role: recep, roleKey: 'receptionist', overrides: o), 2);
    expect(EffectivePermissions.toJson(o), <String, String>{
      'reports.view': 'allow',
      'patients.edit': 'deny',
    });
  });

  test('the editor allows what an allow needs', () {
    final Map<String, PermissionOverride> next = MemberPermissionsEditor.choose(
      recep,
      <String, PermissionOverride>{'patients.view': deny},
      'patients.merge',
      allow,
    );
    expect(next, <String, PermissionOverride>{'patients.merge': allow});
    expect(
      EffectivePermissions.of(role: recep, roleKey: 'receptionist', overrides: next),
      contains('patients.merge'),
    );
  });
}
