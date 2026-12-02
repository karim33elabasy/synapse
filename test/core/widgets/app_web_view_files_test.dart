import 'dart:convert';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' show XFile;
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_web_view_files.dart';
import 'package:synapse/core/widgets/app_web_view_guard.dart';

/// Puts the pieces of one answer back together, as the page does (editor/src/bridge.ts, the guard script).
Map<int, ({String name, String mime, List<int> bytes})> reassemble(
  Iterable<Map<String, Object?>> msgs,
) {
  final Map<int, ({String name, String mime, List<int> bytes})> out =
      <int, ({String name, String mime, List<int> bytes})>{};
  final Map<int, int> next = <int, int>{};
  for (final Map<String, Object?> m in msgs) {
    expect(m['type'], 'picked');
    final int i = m['index']! as int;
    expect(m['seq'], next[i] ?? 0, reason: 'pieces in order');
    next[i] = (next[i] ?? 0) + 1;
    final List<int> got = <int>[...?out[i]?.bytes, ...base64Decode(m['chunk']! as String)];
    out[i] = (name: m['name']! as String, mime: m['mime']! as String, bytes: got);
    if (m['last'] == true) {
      expect(next[i], m['chunks']);
    }
  }
  return out;
}

/// A picked file in memory (its path gives the name, as a real picker's file does).
XFile file(String name, int size, {int seed = 1}) => XFile.fromData(
  Uint8List.fromList(List<int>.generate(size, (int i) => (i * seed) & 0xff)),
  name: name,
  path: name,
);

const WebPickRequest images = WebPickRequest(
  id: 'p1',
  accept: <String>['image/jpeg', 'image/png', 'image/webp'],
  multiple: true,
);

void main() {
  setUp(WebFilePicker.reset);

  group('pick request', () {
    test('a well-formed request is read; accept is trimmed and lower-cased', () {
      final WebPickRequest? r = WebPickRequest.parse(<String, Object?>{
        'v': 1,
        'type': 'pick',
        'id': 'p_abc-1',
        'accept': <Object?>[' Image/PNG ', '.PDF', '', 3],
        'multiple': true,
      });
      expect(r, isNotNull);
      expect(r!.id, 'p_abc-1');
      expect(r.accept, <String>['image/png', '.pdf']);
      expect(r.multiple, isTrue);
    });

    test('anything else is refused', () {
      for (final Object? m in <Object?>[
        null,
        'pick',
        <String, Object?>{'v': 2, 'type': 'pick', 'id': 'a'},
        <String, Object?>{'v': 1, 'type': 'picked', 'id': 'a'},
        <String, Object?>{'v': 1, 'type': 'pick'},
        <String, Object?>{'v': 1, 'type': 'pick', 'id': 'a b'},
        <String, Object?>{'v': 1, 'type': 'pick', 'id': 'x' * 65},
        <String, Object?>{'v': 1, 'type': 'pick', 'id': '"); alert(1); ("'},
      ]) {
        expect(WebPickRequest.parse(m), isNull, reason: '$m');
      }
      // multiple only when exactly true.
      expect(
        WebPickRequest.parse(<String, Object?>{
          'v': 1,
          'type': 'pick',
          'id': 'a',
          'multiple': 'yes',
        })!.multiple,
        isFalse,
      );
    });
  });

  group('types', () {
    test('accept tokens: MIME, wildcard, extension, none', () {
      expect(WebFilePicker.accepts(<String>[], 'x.bin', 'application/octet-stream'), isTrue);
      expect(WebFilePicker.accepts(images.accept, 'a.png', 'image/png'), isTrue);
      expect(WebFilePicker.accepts(images.accept, 'a.gif', 'image/gif'), isFalse);
      expect(WebFilePicker.accepts(<String>['image/*'], 'a.gif', 'image/gif'), isTrue);
      expect(WebFilePicker.accepts(<String>['.pdf'], 'Report.PDF', 'application/pdf'), isTrue);
      expect(WebFilePicker.mimeOf('photo.JPG'), 'image/jpeg');
      expect(WebFilePicker.mimeOf('x.unknown', fallback: 'text/x-foo'), 'text/x-foo');
      expect(WebFilePicker.mimeOf('x.unknown'), 'application/octet-stream');
    });

    test('the native filter: extensions for known types, none when a type is unknown', () {
      expect(WebFilePicker.extensionsFor(images.accept), <String>['jpeg', 'jpg', 'png', 'webp']);
      expect(WebFilePicker.extensionsFor(<String>['.pdf', 'image/png']), <String>['pdf', 'png']);
      expect(WebFilePicker.extensionsFor(<String>['application/x-foo']), isNull);
      expect(WebFilePicker.extensionsFor(<String>[]), isNull);
    });
  });

  group('pick', () {
    test('the files chosen are read; wrong types and files over the cap are left out', () async {
      final WebPickOutcome o = await WebFilePicker.pick(
        images,
        native: (_) async => <XFile>[
          file('a.png', 10),
          file('b.gif', 10),
          file('big.jpg', WebFilePicker.maxFileBytes + 1),
          file('c.webp', 5),
        ],
      );
      expect(o, isA<WebPickDone>());
      final WebPickDone d = o as WebPickDone;
      expect(d.files.map((WebPickedFile f) => '${f.name} ${f.mime}'), <String>[
        'a.png image/png',
        'c.webp image/webp',
      ]);
      expect(d.skipped, 2);
    });

    test('at most maxFiles, or one when multiple is off', () async {
      final List<XFile> many = <XFile>[
        for (int i = 0; i < WebFilePicker.maxFiles + 3; i++) file('p$i.png', 2),
      ];
      final WebPickDone d =
          await WebFilePicker.pick(images, native: (_) async => many) as WebPickDone;
      expect(d.files, hasLength(WebFilePicker.maxFiles));
      expect(d.skipped, 3);
      final WebPickDone one =
          await WebFilePicker.pick(
                const WebPickRequest(id: 'p2', accept: <String>[], multiple: false),
                native: (_) async => many,
              )
              as WebPickDone;
      expect(one.files, hasLength(1));
    });

    test('cancel, nothing usable and a picker that cannot open', () async {
      expect(await WebFilePicker.pick(images, native: (_) async => null), isA<WebPickCancelled>());
      expect(
        await WebFilePicker.pick(images, native: (_) async => <XFile>[]),
        isA<WebPickCancelled>(),
      );
      expect(
        await WebFilePicker.pick(
          images,
          native: (_) async => <XFile>[file('huge.png', WebFilePicker.maxFileBytes + 1)],
        ),
        isA<WebPickFailed>().having((WebPickFailed f) => f.code, 'code', 'too_large'),
      );
      expect(
        await WebFilePicker.pick(images, native: (_) async => <XFile>[file('a.pdf', 3)]),
        isA<WebPickFailed>().having((WebPickFailed f) => f.code, 'code', 'not_allowed'),
      );
      expect(
        await WebFilePicker.pick(images, native: (_) async => throw StateError('no panel')),
        isA<WebPickFailed>().having((WebPickFailed f) => f.code, 'code', 'unavailable'),
      );
    });
  });

  group('answers', () {
    test('files are cut into pieces that put back together give the same bytes', () {
      final Uint8List a = Uint8List.fromList(
        List<int>.generate(WebFilePicker.chunkBytes * 2 + 7, (int i) => i & 0xff),
      );
      final Uint8List b = Uint8List.fromList(<int>[1, 2, 3]);
      final List<Map<String, Object?>> msgs = WebFilePicker.messages(
        'p1',
        WebPickDone(<WebPickedFile>[
          WebPickedFile(name: 'a.png', mime: 'image/png', bytes: a),
          WebPickedFile(name: 'b.jpg', mime: 'image/jpeg', bytes: b),
          WebPickedFile(name: 'e.webp', mime: 'image/webp', bytes: Uint8List(0)),
        ], skipped: 1),
      ).toList();
      expect(msgs, hasLength(3 + 1 + 1));
      expect(msgs.every((Map<String, Object?> m) => m['id'] == 'p1' && m['total'] == 3), isTrue);
      expect(msgs.every((Map<String, Object?> m) => m['skipped'] == 1), isTrue);
      // A piece stays well under what evaluateJavascript carries comfortably (512 KiB of base64).
      expect(
        msgs
            .map((Map<String, Object?> m) => (m['chunk']! as String).length)
            .reduce((int x, int y) => x > y ? x : y),
        lessThanOrEqualTo(512 * 1024),
      );
      final Map<int, ({String name, String mime, List<int> bytes})> back = reassemble(msgs);
      expect(back[0]!.bytes, a);
      expect(back[1]!.bytes, b);
      expect(back[2]!.bytes, isEmpty);
      expect(back[2]!.mime, 'image/webp');
    });

    test('cancel and failure are one message each', () {
      expect(
        WebFilePicker.messages('p1', const WebPickCancelled()).toList(),
        <Map<String, Object?>>[
          <String, Object?>{'type': 'pick_cancelled', 'id': 'p1'},
        ],
      );
      expect(
        WebFilePicker.messages('p1', const WebPickFailed('too_large')).toList(),
        <Map<String, Object?>>[
          <String, Object?>{'type': 'pick_failed', 'id': 'p1', 'code': 'too_large'},
        ],
      );
    });

    test('the JavaScript calls the page function only when it exists, with JSON data', () {
      final String js = WebFilePicker.call('synapseEditorHost', <String, Object?>{
        'type': 'pick_failed',
        'id': 'p1',
        'code': '"</script>',
      });
      expect(js, startsWith('if (typeof window.synapseEditorHost === "function")'));
      expect(
        js,
        contains(
          jsonEncode(<String, Object?>{'type': 'pick_failed', 'id': 'p1', 'code': '"</script>'}),
        ),
      );
    });

    test(
      'take answers at once, opens one picker at a time and sends the pieces in order',
      () async {
        final List<String> sent = <String>[];
        final Map<String, Object?> first = WebFilePicker.take(
          images,
          eval: (String js) async => sent.add(js),
          fn: 'synapseEditorHost',
          native: (_) async => <XFile>[file('a.png', 4)],
        );
        expect(first, <String, Object?>{'accepted': true});
        // A second request while the first is open: told "busy".
        WebFilePicker.take(
          const WebPickRequest(id: 'p9', accept: <String>[], multiple: false),
          eval: (String js) async => sent.add(js),
          fn: 'synapseEditorHost',
          native: (_) async => <XFile>[file('b.png', 4)],
        );
        await pumpEventQueue();
        expect(sent.where((String s) => s.contains('"busy"') && s.contains('"p9"')), hasLength(1));
        expect(
          sent.where((String s) => s.contains('"picked"') && s.contains('"p1"')),
          hasLength(1),
        );
        expect(sent.where((String s) => s.contains('"p9"') && s.contains('"picked"')), isEmpty);
      },
    );

    test('right after a cancel a new request is refused (no picker loops)', () async {
      final List<String> sent = <String>[];
      final DateTime t0 = DateTime(2026, 12, 2, 10);
      WebFilePicker.take(
        images,
        eval: (String js) async => sent.add(js),
        fn: 'f',
        native: (_) async => null,
        now: () => t0,
      );
      await pumpEventQueue();
      expect(sent.single, contains('pick_cancelled'));
      WebFilePicker.take(
        const WebPickRequest(id: 'p3', accept: <String>[], multiple: false),
        eval: (String js) async => sent.add(js),
        fn: 'f',
        native: (_) async => <XFile>[file('a.png', 1)],
        now: () => t0.add(const Duration(milliseconds: 300)),
      );
      await pumpEventQueue();
      expect(sent.last, contains('"busy"'));
    });
  });

  group('guard script', () {
    test(
      'intercepts clicks, click() and showPicker on file inputs, and answers to its own receiver',
      () {
        const String s = WebFileGuard.script;
        expect(s, contains("document.addEventListener('click'"));
        expect(s, contains('HTMLInputElement.prototype.click = function'));
        expect(s, contains('HTMLInputElement.prototype.showPicker = function'));
        expect(s, contains("callHandler('${WebFileGuard.handler}'"));
        expect(s, contains('window.${WebFileGuard.receiver} = function'));
        expect(s, contains('new DataTransfer()'));
        expect(s, contains("dispatchEvent(new Event('change'"));
      },
    );

    test('runs at document start in every frame', () {
      final UserScript u = WebFileGuard.userScript();
      expect(u.forMainFrameOnly, isFalse);
      expect(u.injectionTime, UserScriptInjectionTime.AT_DOCUMENT_START);
    });
  });
}
