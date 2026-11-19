import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:synapse/core/tts/data/model_store.dart';
import 'package:synapse/core/tts/domain/tts_voice.dart';

/// Real sockets: flutter_test answers every HttpClient request with 400 otherwise.
class _RealHttp extends HttpOverrides {}

void main() {
  setUpAll(() => HttpOverrides.global = _RealHttp());
  test('tool/tts_mirror.sh serves the same voice package as the app', () {
    final String sh = File('tool/tts_mirror.sh').readAsStringSync();
    const TtsVoicePack pack = TtsVoicePacks.supertonic;
    expect(sh, contains('PACK=${pack.folder}\n'));
    expect(sh, contains('ARCHIVE=${pack.archive}\n'));
    expect(sh, contains('SHA256=${pack.sha256}\n'));
    final String inner = pack.archive.replaceAll('.tar.bz2', '');
    for (final MapEntry<String, String> f in pack.files.entries) {
      expect(sh, contains('"${f.key}:\$INNER/${f.value.substring(inner.length + 1)}"'));
    }
  });

  test('a debug mirror installs the voice without the internet', () async {
    final Directory tmp = await Directory.systemTemp.createTemp('tts_mirror');
    final HttpServer server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    const TtsVoicePack pack = TtsVoicePacks.supertonic;
    server.listen((HttpRequest r) {
      r.response.add(List<int>.filled(16, 1));
      r.response.close();
    });
    try {
      final List<String> logs = <String>[];
      final ModelStore store = ModelStore(
        root: () async => Directory(p.join(tmp.path, 'tts')),
        mirrors: <Uri>[Uri.parse('http://127.0.0.1:${server.port}')],
        log: logs.add,
      );
      await store.download(pack);
      expect(await store.isInstalled(pack), isTrue);
      expect(logs.single, contains('copied from the computer'));
    } finally {
      await server.close(force: true);
      await tmp.delete(recursive: true);
    }
  });

  test('a mirror that is not there leaves nothing behind', () async {
    final Directory tmp = await Directory.systemTemp.createTemp('tts_mirror');
    final HttpServer server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((HttpRequest r) {
      r.response.statusCode = HttpStatus.notFound;
      r.response.close();
    });
    final Uri mirror = Uri.parse('http://127.0.0.1:${server.port}');
    try {
      // The real download is not reached: the internet client fails at once.
      final ModelStore store = ModelStore(
        root: () async => Directory(p.join(tmp.path, 'tts')),
        mirrors: <Uri>[mirror],
        client: () => HttpClient()..findProxy = (_) => 'PROXY 127.0.0.1:1',
      );
      await expectLater(store.download(TtsVoicePacks.supertonic), throwsA(anything));
      expect(Directory(p.join(tmp.path, 'tts', 'supertonic-3.mirror')).existsSync(), isFalse);
      expect(await store.isInstalled(TtsVoicePacks.supertonic), isFalse);
    } finally {
      await server.close(force: true);
      await tmp.delete(recursive: true);
    }
  });
}
