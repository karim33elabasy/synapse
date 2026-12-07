import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:synapse/core/app_gate/domain/app_updater.dart';
import 'package:synapse/core/app_gate/domain/entities/app_lease.dart';
import 'package:synapse/core/utils/app_logger.dart';

/// The release page when the lease has none (the public GitHub releases of the app).
const String defaultDownloadPage = 'https://github.com/karim33elabasy/synapse/releases';

/// In-app update.
///
/// * Windows, installed with the SYNAPSE installer (an `unins000.exe` beside the app): downloads
///   `SYNAPSE-<ver>-windows-x64-setup.exe` to a new temporary folder with progress, checks its SHA-256 against the
///   release's `SHA256SUMS.txt` (both over HTTPS from the same release), refuses and deletes it on any mismatch, then
///   starts the installer and closes the app so no file is in use. The installer (windows/installer/synapse.iss)
///   upgrades in place under the same AppId, closes running copies and never touches the data folder.
/// * A store install (the lease says so), or a PC that must move to the store: opens the store page.
/// * Microsoft Store and portable copies, Android, macOS and Linux: opens the file or page in the browser (the Store
///   updates its own copy; Android's own installer, the .dmg and the .deb take it from there).
class AppUpdaterImpl implements AppUpdater {
  AppUpdaterImpl({
    required this.launch,
    required this.beforeQuit,
    this.quit = _exit,
    HttpClient Function()? client,
    String? executable,
    bool? isWindows,
  }) : _client = client ?? HttpClient.new,
       _exe = executable ?? (kIsWeb ? '' : Platform.resolvedExecutable),
       _windows = isWindows ?? (!kIsWeb && Platform.isWindows);

  /// Opens a link in the browser.
  final Future<bool> Function(Uri uri) launch;

  /// Saves what must be saved before the app closes (the clock, the database).
  final Future<void> Function() beforeQuit;
  final void Function() quit;
  final HttpClient Function() _client;
  final String _exe;
  final bool _windows;

  static void _exit() => exit(0);

  static const Duration idleLimit = Duration(seconds: 30);

  String get _platform => kIsWeb ? 'web' : Platform.operatingSystem;

  @override
  bool get canInstall {
    if (!_windows) {
      return false;
    }
    final String dir = p.dirname(_exe);
    return !dir.toLowerCase().contains(r'\windowsapps\') &&
        File(p.join(dir, 'unins000.exe')).existsSync();
  }

  @override
  Future<void> openWebsite(AppLease? lease) async {
    final String page = lease?.downloadPage ?? '';
    await launch(Uri.parse(page.startsWith('https://') ? page : defaultDownloadPage));
  }

  @override
  Stream<UpdateProgress> update(AppLease lease) async* {
    // A store install is updated by its store: never download a file over it.
    final String? store = lease.storeUrl;
    if (lease.fromStore || !lease.installAllowed) {
      if (store != null) {
        await launch(Uri.parse(store));
      } else {
        await openWebsite(lease);
      }
      yield const UpdateProgress(UpdateStep.opened);
      return;
    }
    if (!canInstall) {
      final String? file = switch (_platform) {
        'android' => lease.fileUrl('android', 'android-universal.apk'),
        'macos' => lease.fileUrl('macos', 'macos-universal.dmg'),
        'windows' => null,
        _ => null,
      };
      if (file != null && file.startsWith('https://')) {
        await launch(Uri.parse(file));
      } else {
        await openWebsite(lease);
      }
      yield const UpdateProgress(UpdateStep.opened);
      return;
    }
    final String name = 'SYNAPSE-${lease.latestVersion}-windows-x64-setup.exe';
    final Uri url = Uri.parse(lease.fileUrl('windows', 'windows-x64-setup.exe'));
    final Uri sumsUrl = Uri.parse(lease.sumsUrl);
    if (url.scheme != 'https' || sumsUrl.scheme != 'https') {
      yield const UpdateProgress(UpdateStep.failed);
      return;
    }
    Directory? dir;
    try {
      yield const UpdateProgress(UpdateStep.downloading);
      final String? expected = expectedSum(await _text(sumsUrl), name);
      if (expected == null) {
        yield const UpdateProgress(UpdateStep.failed);
        return;
      }
      dir = await Directory.systemTemp.createTemp('synapse-update-');
      final File file = File(p.join(dir.path, name));
      final StreamController<UpdateProgress> progress = StreamController<UpdateProgress>();
      final Future<String> hashing = _download(url, file, (int pct) {
        progress.add(UpdateProgress(UpdateStep.downloading, pct));
      }).whenComplete(progress.close);
      // Awaited below, after the progress; marked handled so an early failure is not reported twice.
      hashing.ignore();
      yield* progress.stream;
      final String actual = await hashing;
      yield const UpdateProgress(UpdateStep.verifying);
      if (actual != expected) {
        AppLogger.warn('update: the download did not match SHA256SUMS.txt; deleted');
        await dir.delete(recursive: true);
        yield const UpdateProgress(UpdateStep.mismatch);
        return;
      }
      yield const UpdateProgress(UpdateStep.starting);
      await beforeQuit();
      // The wizard runs normally (upgrade in place, "Launch SYNAPSE" at the end); /SP- skips the first question,
      // /CLOSEAPPLICATIONS closes any other open copy of the app.
      await Process.start(file.path, const <String>[
        '/SP-',
        '/CLOSEAPPLICATIONS',
      ], mode: ProcessStartMode.detached);
      quit();
    } on Object catch (e) {
      AppLogger.error('update failed: ${e.runtimeType}');
      if (dir != null && await dir.exists()) {
        await dir.delete(recursive: true);
      }
      yield const UpdateProgress(UpdateStep.failed);
    }
  }

  /// The SHA-256 (lowercase hex) of [fileName] in a `sha256sum` listing, or null when it is not listed.
  static String? expectedSum(String listing, String fileName) {
    for (final String line in listing.split('\n')) {
      final Match? m = RegExp(r'^([0-9a-fA-F]{64})\s+\*?(.+?)\s*$').firstMatch(line.trim());
      if (m != null && m.group(2) == fileName) {
        return m.group(1)!.toLowerCase();
      }
    }
    return null;
  }

  Future<String> _text(Uri url) async {
    final HttpClient http = _client()..connectionTimeout = idleLimit;
    try {
      final HttpClientResponse res = await (await http.getUrl(url)).close();
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${res.statusCode}', uri: url);
      }
      final List<int> bytes = <int>[];
      await for (final List<int> chunk in res.timeout(idleLimit)) {
        bytes.addAll(chunk);
        if (bytes.length > 1 << 20) {
          throw const FormatException('checksums too large');
        }
      }
      return String.fromCharCodes(bytes);
    } finally {
      http.close(force: true);
    }
  }

  /// Streams [url] into [file], reporting whole percents, and returns the SHA-256 of what was written.
  Future<String> _download(Uri url, File file, void Function(int pct) onPercent) async {
    final HttpClient http = _client()..connectionTimeout = idleLimit;
    final _DigestSink digest = _DigestSink();
    final ByteConversionSink hasher = sha256.startChunkedConversion(digest);
    final IOSink sink = file.openWrite();
    try {
      final HttpClientResponse res = await (await http.getUrl(url)).close();
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${res.statusCode}', uri: url);
      }
      final int total = res.contentLength;
      int got = 0;
      int last = -1;
      await for (final List<int> chunk in res.timeout(idleLimit)) {
        sink.add(chunk);
        hasher.add(chunk);
        got += chunk.length;
        final int pct = total > 0 ? (got * 100 ~/ total).clamp(0, 100) : 0;
        if (pct != last) {
          last = pct;
          onPercent(pct);
        }
      }
      if (total > 0 && got != total) {
        throw HttpException('download stopped at $got of $total bytes', uri: url);
      }
    } finally {
      await sink.flush();
      await sink.close();
      http.close(force: true);
    }
    hasher.close();
    return digest.value.toString();
  }
}

class _DigestSink implements Sink<Digest> {
  Digest? _value;
  Digest get value => _value!;

  @override
  void add(Digest data) => _value = data;

  @override
  void close() {}
}
