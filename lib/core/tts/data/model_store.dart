import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive_io.dart';
import 'package:crypto/crypto.dart';
import 'package:path/path.dart' as p;
import 'package:synapse/core/tts/domain/tts_engine.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';

/// Thrown when a downloaded or chosen file is not the expected voice.
class VoiceChecksumException implements Exception {
  const VoiceChecksumException();
}

/// Voice files on this PC: each package downloaded once from the sherpa-onnx release (or
/// installed from a file copied by hand), checked by SHA-256, then used offline. Only the files a
/// package lists are kept from its archive.
class ModelStore {
  ModelStore({
    required this.root,
    HttpClient Function()? client,
    this.mirrors = const <Uri>[],
    void Function(String message)? log,
  }) : _client = client ?? HttpClient.new,
       _log = log;

  /// Folder of the voices (the app support folder + "tts").
  final Future<Directory> Function() root;
  final HttpClient Function() _client;
  final void Function(String message)? _log;

  /// Development only: places that serve the packages already unpacked
  /// (`<mirror>/<pack folder>/<file>`), tried before the internet. Debug builds use the
  /// developer's computer through `adb reverse` (tool/tts_mirror.sh); release builds use none.
  final List<Uri> mirrors;

  Future<Directory> _dir(TtsVoicePack pack) async =>
      Directory(p.join((await root()).path, pack.folder));

  /// The package's files on disk, or null when one is missing.
  Future<Map<String, String>?> packFiles(TtsVoicePack pack) async {
    final Directory d = await _dir(pack);
    final Map<String, String> out = <String, String>{};
    for (final String name in pack.files.keys) {
      final File f = File(p.join(d.path, name));
      if (!await f.exists() || await f.length() == 0) {
        return null;
      }
      out[name] = f.path;
    }
    return out;
  }

  Future<bool> isInstalled(TtsVoicePack pack) async => await packFiles(pack) != null;

  /// What the engine needs to load [v].
  Future<VoiceFiles?> filesOf(TtsVoice v) async {
    final Map<String, String>? files = await packFiles(v.pack);
    return files == null
        ? null
        : VoiceFiles(files: files, kind: v.kind, speaker: v.speaker, tuning: v.tuning);
  }

  /// No data for this long means the connection is dead (the tablet slept or the app was paused).
  static const Duration idleLimit = Duration(seconds: 30);

  /// Downloads [pack] with progress (0–1), checks it and installs it. A download that stops
  /// (network lost, app sent to the background) keeps what it got: the next call continues from
  /// there with an HTTP Range request instead of starting again from zero.
  Future<void> download(
    TtsVoicePack pack, {
    void Function(double progress)? onProgress,
    bool Function()? cancelled,
    void Function()? onInstalling,
  }) async {
    final Directory base = await root();
    await base.create(recursive: true);
    for (final Uri m in mirrors) {
      if (await _fromMirror(m, pack, onProgress: onProgress, onInstalling: onInstalling)) {
        return;
      }
    }
    final File tmp = File(p.join(base.path, '${pack.folder}.download'));
    final HttpClient http = _client()..connectionTimeout = idleLimit;
    bool keepPart = true;
    try {
      int have = await tmp.exists() ? await tmp.length() : 0;
      if (have >= pack.archiveBytes) {
        have = 0; // a stale or oversized part: start again
      }
      final HttpClientRequest req = await http.getUrl(pack.url);
      if (have > 0) {
        req.headers.set(HttpHeaders.rangeHeader, 'bytes=$have-');
      }
      final HttpClientResponse res = await req.close();
      final bool resumed = have > 0 && res.statusCode == HttpStatus.partialContent;
      if (res.statusCode != HttpStatus.ok && !resumed) {
        throw HttpException('HTTP ${res.statusCode}', uri: pack.url);
      }
      if (!resumed) {
        have = 0;
      }
      final int total = pack.archiveBytes;
      final IOSink sink = tmp.openWrite(mode: resumed ? FileMode.append : FileMode.write);
      int got = have;
      try {
        await for (final List<int> chunk in res.timeout(idleLimit)) {
          if (cancelled?.call() ?? false) {
            keepPart = false;
            throw const VoiceDownloadCancelled();
          }
          sink.add(chunk);
          got += chunk.length;
          onProgress?.call(total == 0 ? 0 : (got / total).clamp(0, 1).toDouble());
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
      if (got < total) {
        throw HttpException('download stopped at $got of $total bytes', uri: pack.url);
      }
      // Checking and unpacking a large archive takes a while on a tablet: say so instead of
      // leaving the bar at 100%.
      onInstalling?.call();
      keepPart = false;
      await installArchive(pack, tmp.path);
    } finally {
      http.close(force: true);
      if (!keepPart && await tmp.exists()) {
        await tmp.delete();
      }
    }
  }

  /// Copies [pack]'s unpacked files from [mirror]. False (and nothing changed) when the mirror
  /// is not there or a file is missing: the caller then downloads from the internet.
  Future<bool> _fromMirror(
    Uri mirror,
    TtsVoicePack pack, {
    void Function(double progress)? onProgress,
    void Function()? onInstalling,
  }) async {
    final Directory dir = await _dir(pack);
    final Directory staging = Directory('${dir.path}.mirror');
    final HttpClient http = _client()..connectionTimeout = const Duration(seconds: 2);
    try {
      if (await staging.exists()) {
        await staging.delete(recursive: true);
      }
      await staging.create(recursive: true);
      final int total = pack.installedBytes;
      int got = 0;
      for (final String name in pack.files.keys) {
        final Uri u = mirror.replace(
          path: '${mirror.path}/${pack.folder}/$name'.replaceAll('//', '/'),
        );
        final HttpClientResponse res = await (await http.getUrl(u)).close();
        if (res.statusCode != HttpStatus.ok) {
          throw HttpException('HTTP ${res.statusCode}', uri: u);
        }
        final IOSink sink = File(p.join(staging.path, name)).openWrite();
        try {
          await for (final List<int> chunk in res.timeout(idleLimit)) {
            sink.add(chunk);
            got += chunk.length;
            onProgress?.call(total == 0 ? 0 : (got / total).clamp(0, 1).toDouble());
          }
        } finally {
          await sink.close();
        }
      }
      onInstalling?.call();
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
      await staging.rename(dir.path);
      _log?.call('tts: ${pack.id} copied from the computer ($mirror), ${got ~/ 1048576} MB');
      return true;
    } on Object catch (e) {
      _log?.call('tts: no voice from $mirror (${e.runtimeType}), downloading from the internet');
      if (await staging.exists()) {
        await staging.delete(recursive: true);
      }
      return false;
    } finally {
      http.close(force: true);
    }
  }

  /// Bytes of [pack] already downloaded by an earlier, interrupted download.
  Future<int> partialBytes(TtsVoicePack pack) async {
    final File tmp = File(p.join((await root()).path, '${pack.folder}.download'));
    return await tmp.exists() ? tmp.length() : 0;
  }

  /// Checks [archivePath] against [pack] and unpacks the files it lists (off the UI thread).
  Future<void> installArchive(TtsVoicePack pack, String archivePath) async {
    final String hash = await Isolate.run(() => _sha256(archivePath));
    if (hash != pack.sha256) {
      throw const VoiceChecksumException();
    }
    final Directory dir = await _dir(pack);
    final String target = dir.path;
    final String staging = '$target.staging';
    final Map<String, String> wanted = <String, String>{
      for (final MapEntry<String, String> e in pack.files.entries) e.value: e.key,
    };
    await Isolate.run(() => _extract(archivePath, staging, wanted));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await Directory(staging).rename(target);
  }

  /// The package a chosen archive file is (by its name, then by its checksum).
  Future<TtsVoicePack?> identify(String archivePath) async {
    final TtsVoicePack? byName = TtsVoicePacks.byArchive(p.basename(archivePath));
    if (byName != null) {
      return byName;
    }
    final String hash = await Isolate.run(() => _sha256(archivePath));
    return TtsVoicePacks.all.where((TtsVoicePack v) => v.sha256 == hash).firstOrNull;
  }

  Future<void> remove(TtsVoicePack pack) async {
    final Directory d = await _dir(pack);
    if (await d.exists()) {
      await d.delete(recursive: true);
    }
  }

  static Future<String> _sha256(String path) async {
    final Digest d = await sha256.bind(File(path).openRead()).first;
    return d.toString();
  }

  /// Unpacks the archive entries named in [wanted] (path in archive → local name).
  static void _extract(String archive, String staging, Map<String, String> wanted) {
    final Directory out = Directory(staging);
    if (out.existsSync()) {
      out.deleteSync(recursive: true);
    }
    out.createSync(recursive: true);
    final String tar = '$staging/archive.tar';
    final InputFileStream bz = InputFileStream(archive);
    final OutputFileStream tarOut = OutputFileStream(tar);
    try {
      BZip2Decoder().decodeStream(bz, tarOut);
    } finally {
      bz.closeSync();
      tarOut.closeSync();
    }
    final InputFileStream tarIn = InputFileStream(tar);
    try {
      final Archive files = TarDecoder().decodeStream(tarIn);
      final Set<String> found = <String>{};
      for (final ArchiveFile f in files) {
        final String name = f.name.replaceFirst(RegExp(r'^\./'), '');
        final String? local = wanted[name];
        if (local == null) {
          continue;
        }
        final OutputFileStream o = OutputFileStream(p.join(staging, local));
        try {
          f.writeContent(o);
        } finally {
          o.closeSync();
        }
        found.add(name);
      }
      if (found.length != wanted.length) {
        throw const VoiceChecksumException();
      }
    } finally {
      tarIn.closeSync();
      File(tar).deleteSync();
    }
  }
}

/// The owner cancelled a voice download.
class VoiceDownloadCancelled implements Exception {
  const VoiceDownloadCancelled();
}
