import 'dart:convert';

import 'package:synapse/core/auth/domain/entities/permission_catalogue.dart';

/// A person's own setting for one permission (specs/031 decision A): follow the role, open it, or close it.
enum PermissionOverride {
  inherit('inherit'),
  allow('allow'),
  deny('deny');

  const PermissionOverride(this.value);

  final String value;

  static PermissionOverride fromValue(Object? v) => switch (v) {
    'allow' => allow,
    'deny' => deny,
    _ => inherit,
  };
}

/// Role permissions + a person's allows − denies (deny wins). Mirrors `public.effective_permissions()` (migration
/// 20270560050000): the owner role and the Synapse team ignore overrides; an allow of a key outside the catalogue or
/// of an owner-only key gives nothing; a key whose requirement is no longer held goes too.
abstract final class EffectivePermissions {
  static const Set<String> _protectedRoles = <String>{'owner', 'synapse_team'};

  /// `members.permission_overrides` as stored (a JSON string on the PC, a map from the API). Unreadable = none.
  static Map<String, PermissionOverride> parse(Object? raw) {
    Object? v = raw;
    if (v is String) {
      if (v.isEmpty) {
        return const <String, PermissionOverride>{};
      }
      try {
        v = jsonDecode(v);
      } on Object {
        return const <String, PermissionOverride>{};
      }
    }
    if (v is! Map) {
      return const <String, PermissionOverride>{};
    }
    final Map<String, PermissionOverride> out = <String, PermissionOverride>{};
    v.forEach((Object? k, Object? o) {
      final PermissionOverride p = PermissionOverride.fromValue(o);
      if (k is String && p != PermissionOverride.inherit) {
        out[k] = p;
      }
    });
    return out;
  }

  /// Keys whose value is `true` in a stored permission map (`roles.permissions`).
  static Set<String> keysOf(Object? raw) {
    Object? v = raw;
    if (v is String) {
      if (v.isEmpty) {
        return <String>{};
      }
      try {
        v = jsonDecode(v);
      } on Object {
        return <String>{};
      }
    }
    if (v is! Map) {
      return <String>{};
    }
    return <String>{
      for (final MapEntry<Object?, Object?> e in v.entries)
        if (e.key is String && e.value == true) e.key! as String,
    };
  }

  /// The permission keys the person holds.
  static Set<String> of({
    required Set<String> role,
    required String? roleKey,
    required Map<String, PermissionOverride> overrides,
  }) {
    final Set<String> v = <String>{...role};
    if (_protectedRoles.contains(roleKey) || overrides.isEmpty) {
      return v;
    }
    overrides.forEach((String k, PermissionOverride o) {
      if (o == PermissionOverride.allow &&
          PermissionCatalogue.byKey.containsKey(k) &&
          !PermissionCatalogue.ownerOnly.contains(k)) {
        v.add(k);
      }
    });
    overrides.forEach((String k, PermissionOverride o) {
      if (o == PermissionOverride.deny) {
        v.remove(k);
      }
    });
    while (true) {
      final List<String> drop = <String>[
        for (final PermissionDef d in PermissionCatalogue.all)
          if (v.contains(d.key) && d.requires.any((String r) => !v.contains(r))) d.key,
      ];
      if (drop.isEmpty) {
        return v;
      }
      v.removeAll(drop);
    }
  }

  /// Only what differs from the role (what the server keeps): an allow of a role key or a deny of a missing key says
  /// nothing.
  static Map<String, PermissionOverride> clean(
    Set<String> role,
    Map<String, PermissionOverride> overrides,
  ) => <String, PermissionOverride>{
    for (final MapEntry<String, PermissionOverride> e in overrides.entries)
      if ((e.value == PermissionOverride.allow && !role.contains(e.key)) ||
          (e.value == PermissionOverride.deny && role.contains(e.key)))
        e.key: e.value,
  };

  /// How many permissions the person holds differently from the role ("differs from the role in 3").
  static int differences({
    required Set<String> role,
    required String? roleKey,
    required Map<String, PermissionOverride> overrides,
  }) {
    final Set<String> eff = of(role: role, roleKey: roleKey, overrides: overrides);
    return eff.difference(role).length + role.difference(eff).length;
  }

  /// The map sent to `set_member_permissions` (only allow / deny).
  static Map<String, String> toJson(Map<String, PermissionOverride> overrides) => <String, String>{
    for (final MapEntry<String, PermissionOverride> e in overrides.entries)
      if (e.value != PermissionOverride.inherit) e.key: e.value.value,
  };
}
