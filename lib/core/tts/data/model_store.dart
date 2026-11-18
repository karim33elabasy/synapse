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

/// Voice files on this PC: downloaded once from the sherpa-onnx release (or installed from a file
/// copied by hand), checked by SHA-256, then used offline. Only the model and its tokens are kept
/// from each archive.
class ModelStore {
  ModelStore({required this.root, HttpClient Function()? client})
    : _client = client ?? HttpClient.new;

  /// Folder of the voices (the app support folder + "tts").
  final Future<Directory> Function() root;
  final HttpClient Function() _client;

  static const String _model = 'model.onnx';
  static const String _tokens = 'tokens.txt';

  Future<Directory> _dir(TtsVoice v) async => Directory(p.join((await root()).path, v.folder));

  Future<VoiceFiles?> filesOf(TtsVoice v) async {
    final Directory d = await _dir(v);
    final File m = File(p.join(d.path, _model));
    final File t = File(p.join(d.path, _tokens));
    if (await m.exists() && await t.exists() && await m.length() > 0) {
      return VoiceFiles(model: m.path, tokens: t.path);
    }
    return null;
  }

  Future<bool> isInstalled(TtsVoice v) async => await filesOf(v) != null;

  /// Downloads [v] with progress (0–1), checks it and installs it.
  Future<void> download(TtsVoice v, {void Function(double progress)? onProgress}) async {
    final Directory base = await root();
    await base.create(recursive: true);
    final File tmp = File(p.join(base.path, '${v.folder}.download'));
    final HttpClient http = _client();
    try {
      final HttpClientRequest req = await http.getUrl(v.url);
      final HttpClientResponse res = await req.close();
      if (res.statusCode != HttpStatus.ok) {
        throw HttpException('HTTP ${res.statusCode}', uri: v.url);
      }
      final int total = res.contentLength > 0 ? res.contentLength : v.archiveBytes;
      final IOSink sink = tmp.openWrite();
      int got = 0;
      try {
        await for (final List<int> chunk in res) {
          sink.add(chunk);
          got += chunk.length;
          onProgress?.call(total == 0 ? 0 : (got / total).clamp(0, 1).toDouble());
        }
      } finally {
        await sink.close();
      }
      await installArchive(v, tmp.path);
    } finally {
      http.close(force: true);
      if (await tmp.exists()) {
        await tmp.delete();
      }
    }
  }

  /// Checks [archivePath] against [v] and unpacks its model and tokens (off the UI thread).
  Future<void> installArchive(TtsVoice v, String archivePath) async {
    final String hash = await Isolate.run(() => _sha256(archivePath));
    if (hash != v.sha256) {
      throw const VoiceChecksumException();
    }
    final Directory dir = await _dir(v);
    final String target = dir.path;
    final String staging = '$target.staging';
    final String modelPath = v.modelPath;
    final String tokensPath = v.tokensPath;
    await Isolate.run(() => _extract(archivePath, staging, modelPath, tokensPath));
    if (await dir.exists()) {
      await dir.delete(recursive: true);
    }
    await Directory(staging).rename(target);
  }

  /// The voice a chosen archive file is (by its name, then by its checksum).
  Future<TtsVoice?> identify(String archivePath) async {
    final TtsVoice? byName = TtsVoices.byArchive(p.basename(archivePath));
    if (byName != null) {
      return byName;
    }
    final String hash = await Isolate.run(() => _sha256(archivePath));
    return TtsVoices.all.where((TtsVoice v) => v.sha256 == hash).firstOrNull;
  }

  Future<void> remove(TtsVoice v) async {
    final Directory d = await _dir(v);
    if (await d.exists()) {
      await d.delete(recursive: true);
    }
  }

  static Future<String> _sha256(String path) async {
    final Digest d = await sha256.bind(File(path).openRead()).first;
    return d.toString();
  }

  static void _extract(String archive, String staging, String modelPath, String tokensPath) {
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
      bool model = false;
      bool tokens = false;
      for (final ArchiveFile f in files) {
        final String name = f.name.replaceFirst(RegExp(r'^\./'), '');
        if (name == modelPath || name == tokensPath) {
          final String dest = p.join(staging, name == modelPath ? _model : _tokens);
          final OutputFileStream o = OutputFileStream(dest);
          try {
            f.writeContent(o);
          } finally {
            o.closeSync();
          }
          model |= name == modelPath;
          tokens |= name == tokensPath;
        }
      }
      if (!model || !tokens) {
        throw const VoiceChecksumException();
      }
    } finally {
      tarIn.closeSync();
      File(tar).deleteSync();
    }
  }
}
