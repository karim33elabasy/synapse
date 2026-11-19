// Puts the announcer's voice on a test device from this computer, so a fresh install does not
// download 120 MB again on the tablet.
//
// The archive is downloaded once into ~/.cache/synapse-tts, checked by SHA-256 and unpacked here;
// only the files the app keeps are copied to the device, already unpacked (no slow unpacking on
// the tablet). Works with debug builds (it uses `adb shell run-as`).
//
//   dart run tool/push_tts_voice.dart                 # the default voices, the only device
//   dart run tool/push_tts_voice.dart -s R52N80B5KRY  # a chosen device
//   dart run tool/push_tts_voice.dart --all           # every voice package
//   dart run tool/push_tts_voice.dart --mac           # also this Mac's own app (macOS build)
//
// Then restart the app (or press R in `flutter run`): the voice card shows "Ready".
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:synapse/core/tts/domain/tts_voice.dart';

const String androidPackage = 'com.karimelabasy.synapse';
const String macBundleId = 'com.karimelabasy.synapse';

Future<void> main(List<String> args) async {
  if (args.contains('-h') || args.contains('--help')) {
    stdout.writeln('dart run tool/push_tts_voice.dart [-s <serial>] [--all] [--mac] [--no-device]');
    return;
  }
  final int s = args.indexOf('-s');
  final String? serial = s >= 0 && s + 1 < args.length ? args[s + 1] : null;
  final bool all = args.contains('--all');
  final bool mac = args.contains('--mac');
  final bool device = !args.contains('--no-device');

  final List<TtsVoicePack> packs = all
      ? TtsVoicePacks.all
      : <TtsVoicePack>{
          TtsVoices.byId(TtsVoices.defaultArabic)!.pack,
          TtsVoices.byId(TtsVoices.defaultEnglish)!.pack,
        }.toList();

  final String home = Platform.environment['HOME'] ?? Directory.current.path;
  final Directory cache = Directory(p.join(home, '.cache', 'synapse-tts'))
    ..createSync(recursive: true);

  for (final TtsVoicePack pack in packs) {
    stdout.writeln('\n== ${pack.id}');
    final Directory unpacked = await _prepare(pack, cache);
    if (device) {
      await _pushToDevice(pack, unpacked, serial);
    }
    if (mac) {
      await _copyToMac(pack, unpacked);
    }
  }
  stdout.writeln('\nDone. Restart the app (R in flutter run) and the voice card shows Ready.');
}

/// The pack's files unpacked in the cache (downloaded and checked the first time only).
Future<Directory> _prepare(TtsVoicePack pack, Directory cache) async {
  final Directory out = Directory(p.join(cache.path, pack.folder));
  if (pack.files.keys.every((String f) => File(p.join(out.path, f)).existsSync())) {
    stdout.writeln('cached: ${out.path}');
    return out;
  }
  final File archive = File(p.join(cache.path, pack.archive));
  if (!archive.existsSync() || archive.lengthSync() != pack.archiveBytes) {
    await _download(pack.url, archive, pack.archiveBytes);
  }
  stdout.write('checking ... ');
  final String hash = (await sha256.bind(archive.openRead()).first).toString();
  if (hash != pack.sha256) {
    archive.deleteSync();
    _fail(
      'the downloaded file is not the expected voice (checksum); run again to download it again',
    );
  }
  stdout.writeln('ok');
  final Directory staging = Directory('${out.path}.staging');
  if (staging.existsSync()) {
    staging.deleteSync(recursive: true);
  }
  staging.createSync(recursive: true);
  stdout.writeln('unpacking ...');
  await _run('tar', <String>['-xjf', archive.path, '-C', staging.path, ...pack.files.values]);
  if (out.existsSync()) {
    out.deleteSync(recursive: true);
  }
  out.createSync(recursive: true);
  for (final MapEntry<String, String> e in pack.files.entries) {
    File(p.join(staging.path, e.value)).renameSync(p.join(out.path, e.key));
  }
  staging.deleteSync(recursive: true);
  return out;
}

Future<void> _download(Uri url, File to, int expected) async {
  stdout.writeln('downloading $url');
  final HttpClient http = HttpClient();
  try {
    final HttpClientResponse res = await (await http.getUrl(url)).close();
    if (res.statusCode != HttpStatus.ok) {
      _fail('download failed: HTTP ${res.statusCode}');
    }
    final int total = res.contentLength > 0 ? res.contentLength : expected;
    final IOSink sink = to.openWrite();
    int got = 0;
    int shown = -1;
    await for (final List<int> chunk in res) {
      sink.add(chunk);
      got += chunk.length;
      final int pct = total == 0 ? 0 : got * 100 ~/ total;
      if (pct != shown) {
        shown = pct;
        stdout.write('\r  $pct% (${got ~/ 1048576} of ${total ~/ 1048576} MB)');
      }
    }
    await sink.close();
    stdout.writeln();
  } finally {
    http.close(force: true);
  }
}

Future<void> _pushToDevice(TtsVoicePack pack, Directory files, String? serial) async {
  final List<String> adb = <String>[
    if (serial != null) ...<String>['-s', serial],
  ];
  final String tmp = '/data/local/tmp/synapse-tts/${pack.folder}';
  stdout.writeln('pushing to the device ...');
  await _run('adb', <String>[
    ...adb,
    'shell',
    'rm -rf /data/local/tmp/synapse-tts && mkdir -p $tmp',
  ]);
  for (final String name in pack.files.keys) {
    await _run('adb', <String>[...adb, 'push', p.join(files.path, name), '$tmp/$name']);
  }
  await _run('adb', <String>[...adb, 'shell', 'chmod -R a+rX /data/local/tmp/synapse-tts']);
  // The app's support folder on Android is its private files folder: only the app may write it.
  final String copy =
      'mkdir -p files/tts && rm -rf files/tts/${pack.folder} '
      '&& cp -r $tmp files/tts/${pack.folder}';
  final ProcessResult r = await Process.run('adb', <String>[
    ...adb,
    'shell',
    'run-as',
    androidPackage,
    'sh',
    '-c',
    "'$copy'",
  ]);
  await _run('adb', <String>[...adb, 'shell', 'rm -rf /data/local/tmp/synapse-tts']);
  if (r.exitCode != 0 || '${r.stdout}${r.stderr}'.contains('not debuggable')) {
    _fail(
      'could not copy into the app (${r.stdout}${r.stderr}).\n'
      'Install a debug build first (flutter run), then run this again.',
    );
  }
  stdout.writeln('on the device: files/tts/${pack.folder}');
}

Future<void> _copyToMac(TtsVoicePack pack, Directory files) async {
  final String home = Platform.environment['HOME']!;
  // getApplicationSupportDirectory() of the macOS build (sandboxed container, else plain).
  final List<String> roots = <String>[
    p.join(
      home,
      'Library',
      'Containers',
      macBundleId,
      'Data',
      'Library',
      'Application Support',
      macBundleId,
    ),
    p.join(home, 'Library', 'Application Support', macBundleId),
  ];
  final String root = roots.firstWhere(
    (String r) => Directory(p.dirname(r)).existsSync(),
    orElse: () => roots.last,
  );
  final Directory to = Directory(p.join(root, 'tts', pack.folder));
  if (to.existsSync()) {
    to.deleteSync(recursive: true);
  }
  to.createSync(recursive: true);
  for (final String name in pack.files.keys) {
    File(p.join(files.path, name)).copySync(p.join(to.path, name));
  }
  stdout.writeln('on this Mac: ${to.path}');
}

Future<void> _run(String cmd, List<String> args) async {
  final ProcessResult r = await Process.run(cmd, args);
  if (r.exitCode != 0) {
    _fail('$cmd ${args.join(' ')}\n${r.stdout}${r.stderr}');
  }
}

Never _fail(String message) {
  stderr.writeln('\nERROR: $message');
  exit(1);
}
