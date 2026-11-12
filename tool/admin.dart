// Create a clinic as a SYNAPSE platform admin (specs/002-signin-clinic-sync research R20).
//
//   dart run tool/admin.dart --env <local|dev> create-clinic \
//     --name "Clinic name" --branch "Main:MN" [--branch "North:NR"] \
//     --owner-name "Owner Name" --owner-login owner.login --owner-password "first password"
//
// URL and anon key come from env/<env>.json (git-ignored). The platform admin's sign-in name (or email) and
// password are asked on stdin, never as arguments, and are never printed.
import 'dart:convert';
import 'dart:io';

Future<void> main(List<String> args) async {
  final opts = _parse(args);
  final envName = opts.single('env');
  if (opts.command != 'create-clinic' || envName == null) {
    _usage();
    exit(64);
  }

  final envFile = File('env/$envName.json');
  if (!envFile.existsSync()) {
    stderr.writeln('Missing env/$envName.json (copy env.example.json and fill it in).');
    exit(66);
  }
  final env = jsonDecode(envFile.readAsStringSync()) as Map<String, dynamic>;
  final url = (env['SUPABASE_URL'] as String? ?? '').replaceAll(RegExp(r'/+$'), '');
  final anonKey = env['SUPABASE_ANON_KEY'] as String? ?? '';
  if (url.isEmpty || anonKey.isEmpty) {
    stderr.writeln('env/$envName.json needs SUPABASE_URL and SUPABASE_ANON_KEY.');
    exit(66);
  }

  final name = opts.single('name');
  final ownerName = opts.single('owner-name');
  final ownerLogin = opts.single('owner-login');
  final ownerPassword = opts.single('owner-password');
  final branches = opts.all('branch').map(_branch).toList();
  if (name == null ||
      ownerName == null ||
      ownerLogin == null ||
      ownerPassword == null ||
      branches.isEmpty) {
    _usage();
    exit(64);
  }

  stdout.write('Platform admin sign-in name or email: ');
  final adminId = (stdin.readLineSync() ?? '').trim().toLowerCase();
  // A plain sign-in name maps to the internal address; a full email is used as typed.
  final adminEmail = adminId.contains('@') ? adminId : '$adminId@staff.synapse.invalid';
  stdout.write('Platform admin password: ');
  final adminPassword = _readHidden();
  stdout.writeln();

  final http = HttpClient();
  try {
    final token = await _post(http, '$url/auth/v1/token?grant_type=password', anonKey, null, {
      'email': '$adminName@staff.synapse.invalid',
      'password': adminPassword,
    });
    final accessToken = token.body['access_token'] as String?;
    if (token.status != 200 || accessToken == null) {
      stderr.writeln('Sign-in failed (HTTP ${token.status}).');
      exit(1);
    }

    final result = await _post(http, '$url/functions/v1/staff-admin', anonKey, accessToken, {
      'action': 'create_clinic',
      'name': name,
      'branches': branches,
      'owner': {'display_name': ownerName, 'sign_in_name': ownerLogin, 'password': ownerPassword},
    });
    if (result.status == 200) {
      stdout.writeln('Clinic created. id: ${result.body['org_id']}');
    } else {
      stderr.writeln('Refused: ${result.body['code'] ?? 'unknown'} (HTTP ${result.status}).');
      exit(1);
    }
  } finally {
    http.close();
  }
}

Map<String, String> _branch(String spec) {
  final i = spec.lastIndexOf(':');
  if (i < 1 || i == spec.length - 1) {
    stderr.writeln('--branch must look like "Main:MN" (name, colon, 2 to 4 letters).');
    exit(64);
  }
  return {'name': spec.substring(0, i).trim(), 'code': spec.substring(i + 1).trim().toUpperCase()};
}

String _readHidden() {
  final hadEcho = stdin.hasTerminal && stdin.echoMode;
  if (hadEcho) stdin.echoMode = false;
  try {
    return stdin.readLineSync() ?? '';
  } finally {
    if (hadEcho) stdin.echoMode = true;
  }
}

class _Response {
  _Response(this.status, this.body);
  final int status;
  final Map<String, dynamic> body;
}

Future<_Response> _post(
  HttpClient http,
  String url,
  String anonKey,
  String? bearer,
  Map<String, dynamic> body,
) async {
  final req = await http.postUrl(Uri.parse(url));
  req.headers.set('apikey', anonKey);
  req.headers.set('content-type', 'application/json');
  req.headers.set('authorization', 'Bearer ${bearer ?? anonKey}');
  req.add(utf8.encode(jsonEncode(body)));
  final res = await req.close();
  final text = await res.transform(utf8.decoder).join();
  Map<String, dynamic> parsed;
  try {
    parsed = jsonDecode(text) as Map<String, dynamic>;
  } catch (_) {
    parsed = {};
  }
  return _Response(res.statusCode, parsed);
}

class _Opts {
  _Opts(this.command, this._values);
  final String? command;
  final Map<String, List<String>> _values;
  String? single(String key) => _values[key]?.last;
  List<String> all(String key) => _values[key] ?? const [];
}

_Opts _parse(List<String> args) {
  String? command;
  final values = <String, List<String>>{};
  for (var i = 0; i < args.length; i++) {
    final a = args[i];
    if (a.startsWith('--') && i + 1 < args.length) {
      values.putIfAbsent(a.substring(2), () => []).add(args[++i]);
    } else if (!a.startsWith('--')) {
      command ??= a;
    }
  }
  return _Opts(command, values);
}

void _usage() {
  stderr.writeln(
    'Usage: dart run tool/admin.dart --env <local|dev> create-clinic --name … '
    '--branch "Name:CODE" [--branch …] --owner-name … --owner-login … --owner-password …',
  );
}
