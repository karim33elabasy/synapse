import 'package:flutter_test/flutter_test.dart';
import 'package:synapse/core/widgets/app_web_view_files.dart';
import 'package:synapse/features/booking/domain/entities/appointment_entity.dart';
import 'package:synapse/features/booking/domain/rules/booking_rules.dart';
import 'package:synapse/features/sites/domain/editor_bridge.dart';
import 'package:synapse/features/sites/domain/failures/sites_failures.dart';

void main() {
  group('messages from the editor', () {
    test('the five known messages are read', () {
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 1, 'type': 'ready', 'site': 'elmagd'},
        ]),
        isA<EditorReady>().having((EditorReady m) => m.site, 'site', 'elmagd'),
      );
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{
            'v': 1,
            'type': 'saved',
            'page': 'p1',
            'rev': 4,
            'at': '2026-12-01T10:00:00Z',
          },
        ]),
        isA<EditorSaved>().having((EditorSaved m) => m.rev, 'rev', 4),
      );
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 1, 'type': 'publish'},
        ]),
        isA<EditorPublish>(),
      );
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 1, 'type': 'close', 'saved': false},
        ]),
        isA<EditorClose>().having((EditorClose m) => m.saved, 'saved', false),
      );
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 1, 'type': 'rollback', 'number': 3},
        ]),
        isA<EditorRollback>().having((EditorRollback m) => m.number, 'number', 3),
      );
    });

    test('a rollback without a whole version number is ignored', () {
      for (final Object? n in <Object?>[null, '3', 0, -1, 2.5, true]) {
        expect(
          EditorBridge.parse(<Object?>[
            <String, Object?>{'v': 1, 'type': 'rollback', 'number': n},
          ]),
          isNull,
          reason: '$n',
        );
      }
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 1, 'type': 'rollback'},
        ]),
        isNull,
      );
    });

    test('another version, another type or a stray value is ignored', () {
      expect(EditorBridge.parse(<Object?>[]), isNull);
      expect(EditorBridge.parse(<Object?>['publish']), isNull);
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 2, 'type': 'publish'},
        ]),
        isNull,
      );
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 1, 'type': 'eval', 'code': 'x'},
        ]),
        isNull,
      );
    });
  });

  group('navigation lock', () {
    bool ok(String url, {bool main = true}) =>
        EditorBridge.allows(Uri.parse(url), 'elmagd', mainFrame: main);

    test('only the editor of this site', () {
      expect(ok('https://elmagd.bondxtech.com/_editor/?s=abc'), isTrue);
      expect(ok('https://elmagd.bondxtech.com/_editor/'), isTrue);
      expect(ok('https://elmagd.bondxtech.com/_editor/assets/editor.js'), isTrue);
      expect(ok('https://elmagd.bondxtech.com/'), isFalse);
      expect(ok('https://elmagd.bondxtech.com/_editor-evil/'), isFalse);
      expect(ok('https://other.bondxtech.com/_editor/'), isFalse);
      expect(ok('https://elmagd.bondxtech.com.evil.com/_editor/'), isFalse);
      expect(ok('http://elmagd.bondxtech.com/_editor/'), isFalse);
      expect(ok('https://elmagd.bondxtech.com:8443/_editor/'), isFalse);
      expect(ok('https://example.com'), isFalse);
    });

    test('the preview frames may use blank, blob and data pages, the main window may not', () {
      expect(ok('about:blank', main: false), isTrue);
      expect(ok('blob:https://elmagd.bondxtech.com/1', main: false), isTrue);
      expect(ok('about:blank'), isFalse);
      expect(ok('javascript:alert(1)', main: false), isFalse);
    });
  });

  test('the answers to the editor are one call with encoded values', () {
    expect(
      EditorBridge.published(number: 7, url: 'https://elmagd.bondxtech.com'),
      contains('"type":"published","number":7,"url":"https://elmagd.bondxtech.com"'),
    );
    expect(EditorBridge.publishFailed('limited'), contains('"code":"limited"'));
    expect(
      EditorBridge.rolledBack(number: 4, url: 'https://elmagd.bondxtech.com'),
      contains('"type":"rolled_back","number":4,"url":"https://elmagd.bondxtech.com"'),
    );
    expect(
      EditorBridge.rolledBack(number: 4, url: 'https://elmagd.bondxtech.com'),
      startsWith('if (typeof window.synapseEditorHost === "function")'),
    );
    expect(
      EditorBridge.rollbackFailed('not_allowed'),
      contains('"type":"rollback_failed","code":"not_allowed"'),
    );
  });

  test('the Worker\'s limited answer reads in plain words', () {
    expect(SitesFailure.of('limited').messageKey, 'sites.err_limited');
  });

  test('a website request can be moved, and stays a request', () {
    expect(
      AppointmentStatusRules.can(AppointmentStatus.requested, AppointmentAction.reschedule),
      isNull,
    );
    expect(
      AppointmentStatusRules.can(AppointmentStatus.requested, AppointmentAction.arrive),
      isNotNull,
    );
    expect(
      AppointmentStatusRules.can(AppointmentStatus.requested, AppointmentAction.cancel),
      isNotNull,
    );
  });

  group('files (the picker bridge)', () {
    test('"caps" and a well-formed "pick" are read; a bad pick is ignored', () {
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 1, 'type': 'caps'},
        ]),
        isA<EditorCaps>(),
      );
      final EditorMessage? m = EditorBridge.parse(<Object?>[
        <String, Object?>{
          'v': 1,
          'type': 'pick',
          'id': 'pabc123',
          'accept': <String>['image/jpeg', 'image/png', 'image/webp'],
          'multiple': true,
        },
      ]);
      expect(m, isA<EditorPick>());
      final WebPickRequest r = (m! as EditorPick).request;
      expect(r.id, 'pabc123');
      expect(r.accept, <String>['image/jpeg', 'image/png', 'image/webp']);
      expect(r.multiple, isTrue);
      expect(
        EditorBridge.parse(<Object?>[
          <String, Object?>{'v': 1, 'type': 'pick', 'id': 'bad id'},
        ]),
        isNull,
      );
    });

    test('the app announces it can pick, with its caps and platform', () {
      final Map<String, Object?> h = EditorBridge.hostMessage(platform: 'macos');
      expect(h['type'], 'host');
      expect(h['v'], 1);
      expect(h['platform'], 'macos');
      expect(h['caps'], <String, Object?>{
        'pick': true,
        'maxBytes': WebFilePicker.maxFileBytes,
        'maxFiles': WebFilePicker.maxFiles,
      });
      expect(
        EditorBridge.host(platform: 'windows'),
        allOf(
          startsWith('if (typeof window.synapseEditorHost === "function")'),
          contains('"type":"host"'),
          contains('"pick":true'),
          contains('"platform":"windows"'),
        ),
      );
      expect(EditorBridge.receiver, 'synapseEditorHost');
    });
  });
}
