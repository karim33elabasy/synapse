// Generates the pgTAP case block for supabase/tests/licence_states.test.sql from the shared
// contract specs/008-licence-states/contracts/licence-cases.json (slice 008, T006).
// Usage: dart run tool/gen_licence_cases.dart          rewrites the generated block
//        dart run tool/gen_licence_cases.dart --check  exits 1 if the block is stale
import 'dart:convert';
import 'dart:io';

const _casesPath = 'specs/008-licence-states/contracts/licence-cases.json';
const _testPath = 'supabase/tests/licence_states.test.sql';
const _begin = '-- BEGIN GENERATED CASES';
const _end = '-- END GENERATED CASES';

/// Stable ids so a tie on created_at is decided by id, never by luck.
String _lit(Object? v) => v == null ? 'null' : "'${v.toString().replaceAll("'", "''")}'";

String _expectJson(Map<String, dynamic> e) {
  const keys = [
    'state',
    'ends_on',
    'grace_until',
    'days_left',
    'can_write',
    'can_print',
    'can_export',
    'pending_status',
    'has_row',
  ];
  final m = <String, Object?>{for (final k in keys) k: e[k]};
  return "'${jsonEncode(m).replaceAll("'", "''")}'::jsonb";
}

String generate() {
  final data = jsonDecode(File(_casesPath).readAsStringSync()) as Map<String, dynamic>;
  final cases = (data['cases'] as List).cast<Map<String, dynamic>>();
  final judged = (data['judged_at_cases'] as List).cast<Map<String, dynamic>>();
  final b = StringBuffer()
    ..writeln(_begin)
    ..writeln('-- Do not edit by hand: dart run tool/gen_licence_cases.dart')
    ..writeln(
      "set local request.jwt.claims to '{\"sub\":\"a0000000-0000-4000-8000-00000000000a\",\"role\":\"authenticated\"}';",
    );
  for (final c in cases) {
    final tz = c['timezone'] as String;
    final hour = c['day_change_hour'] as int;
    b
      ..writeln('-- case ${c['id']}')
      ..writeln(
        "delete from public.subscriptions where org_id = (select v from fx where k = 'orgA');",
      )
      ..writeln(
        'update public.organizations set timezone = ${_lit(tz)}, '
        "settings = coalesce(settings, '{}'::jsonb) || jsonb_build_object('cash', "
        "coalesce(settings -> 'cash', '{}'::jsonb) || jsonb_build_object('day_change_hour', $hour)) "
        "where id = (select v from fx where k = 'orgA');",
      );
    for (final r in (c['rows'] as List).cast<Map<String, dynamic>>()) {
      final idCol = r['id'] == null ? '' : 'id, ';
      final idVal = r['id'] == null ? '' : '${_lit(r['id'])}, ';
      b.writeln(
        'insert into public.subscriptions (${idCol}org_id, status, starts_on, ends_on, created_by, created_at) '
        "select ${idVal}v, ${_lit(r['status'])}, ${_lit(r['starts_on'])}, ${_lit(r['ends_on'])}, "
        "'a0000000-0000-4000-8000-00000000000a', ${_lit(r['created_at'])}::timestamptz from fx where k = 'orgA';",
      );
    }
    b.writeln(
      "select is(to_jsonb(public.licence_state((select v from fx where k = 'orgA'), "
      "${_lit(c['at'])}::timestamptz)), ${_expectJson(c['expect'] as Map<String, dynamic>)}, ${_lit(c['id'])});",
    );
  }
  for (final j in judged) {
    final now = DateTime.parse(j['server_now'] as String);
    String rel(Object? ts) {
      if (ts == null) return 'null';
      final secs = now.difference(DateTime.parse(ts as String)).inSeconds;
      return "now() - interval '$secs seconds'";
    }

    b.writeln(
      'select is(public._licence_judged_at(${rel(j['device_ts'])}), '
      "${rel(j['expect_judged'])}, ${_lit('judged ${j['id']}')});",
    );
  }
  b.write(_end);
  return b.toString();
}

void main(List<String> args) {
  final check = args.contains('--check');
  final f = File(_testPath);
  if (!f.existsSync()) {
    stderr.writeln('$_testPath is missing');
    exit(1);
  }
  final src = f.readAsStringSync();
  final s = src.indexOf(_begin);
  final e = src.indexOf(_end);
  if (s < 0 || e < s) {
    stderr.writeln('markers not found in $_testPath');
    exit(1);
  }
  final next = src.substring(0, s) + generate() + src.substring(e + _end.length);
  if (check) {
    if (next != src) {
      stderr.writeln(
        '$_testPath generated block is stale: run dart run tool/gen_licence_cases.dart',
      );
      exit(1);
    }
    stdout.writeln('licence cases block is up to date');
    return;
  }
  f.writeAsStringSync(next);
  stdout.writeln('licence cases block rewritten');
}
