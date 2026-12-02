import 'dart:convert';

import 'package:synapse/core/widgets/app_web_view_files.dart';
import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/domain/sites_config.dart';

/// What the website editor says to the app through `window.flutter_inappwebview.callHandler("synapseEditor", msg)`
/// (specs/024 contracts/worker-http.md › Bridge, spec 025 for rollback, the file picker for every upload). Only these
/// messages exist; anything else is ignored.
sealed class EditorMessage {
  const EditorMessage();
}

/// The editor page has loaded.
class EditorReady extends EditorMessage {
  const EditorReady({this.site});

  final String? site;
}

/// A draft page was saved (`rev` is its new revision).
class EditorSaved extends EditorMessage {
  const EditorSaved({this.page, this.rev, this.at});

  final String? page;
  final int? rev;
  final String? at;
}

/// "Publish" was pressed: the app publishes with the member's own session (the editor's cannot).
class EditorPublish extends EditorMessage {
  const EditorPublish();
}

/// "Roll back" pressed in the version history: the live website goes back to version [number] (the app asks first and
/// does it with the member's own session).
class EditorRollback extends EditorMessage {
  const EditorRollback({required this.number});

  final int number;
}

/// The editor asks what the app can do; answered with [EditorBridge.host] as the handler's return value.
class EditorCaps extends EditorMessage {
  const EditorCaps();
}

/// The editor asks for files from the device's own picker (it never opens an `<input type=file>` inside the app).
class EditorPick extends EditorMessage {
  const EditorPick(this.request);

  final WebPickRequest request;
}

/// The editor wants to close; [saved] says whether everything is saved.
class EditorClose extends EditorMessage {
  const EditorClose({required this.saved});

  final bool saved;
}

/// How the editor was opened: inside the app, in the system browser (no web view here), or not at all.
enum EditorOpened { inApp, browser, failed }

/// What publishing from the editor came to: [published], or the short [code] of why not.
class EditorPublishAnswer {
  const EditorPublishAnswer.done(SitePublished this.published) : code = null;
  const EditorPublishAnswer.failed(String this.code) : published = null;

  final SitePublished? published;
  final String? code;
}

/// Publishes the website for the editor (the member's own session, not the editor's).
typedef EditorPublisher = Future<EditorPublishAnswer> Function();

/// What a rollback from the editor came to: the version now [published], or the short [code] of why not.
class EditorRollbackAnswer {
  const EditorRollbackAnswer.done(SitePublished this.published) : code = null;
  const EditorRollbackAnswer.failed(String this.code) : published = null;

  final SitePublished? published;
  final String? code;
}

/// Rolls the live website back to a version for the editor (the member's own session, needs `sites.publish`).
typedef EditorRoller = Future<EditorRollbackAnswer> Function(int number);

/// Shows the editor at [url] (a one-time address of [subdomain]'s site) until it is closed; [publish] answers
/// the editor's "Publish" and [rollback] its version history's "Roll back".
typedef EditorOpener =
    Future<EditorOpened> Function(
      Uri url,
      String subdomain,
      EditorPublisher publish,
      EditorRoller rollback,
    );

/// The bridge's rules in plain Dart, so they can be tested without a web view.
abstract final class EditorBridge {
  /// The JS handler's name the editor calls.
  static const String handler = 'synapseEditor';

  /// The protocol version of the messages.
  static const int version = 1;

  /// The message in the handler's arguments, or null when it is not one this app knows (wrong version, an
  /// unknown type, not a map).
  static EditorMessage? parse(List<dynamic> args) {
    if (args.isEmpty) {
      return null;
    }
    final Object? m = args.first;
    if (m is! Map || m['v'] != version) {
      return null;
    }
    return switch (m['type']) {
      'ready' => EditorReady(site: m['site'] is String ? m['site'] as String : null),
      'saved' => EditorSaved(
        page: m['page']?.toString(),
        rev: m['rev'] is num ? (m['rev'] as num).toInt() : null,
        at: m['at'] is String ? m['at'] as String : null,
      ),
      'publish' => const EditorPublish(),
      'rollback' =>
        m['number'] is num &&
                (m['number'] as num) >= 1 &&
                (m['number'] as num) == (m['number'] as num).truncate()
            ? EditorRollback(number: (m['number'] as num).toInt())
            : null,
      'close' => EditorClose(saved: m['saved'] == true),
      'caps' => const EditorCaps(),
      'pick' => switch (WebPickRequest.parse(m)) {
        final WebPickRequest r => EditorPick(r),
        null => null,
      },
      _ => null,
    };
  }

  /// Whether the editor's own window may show [uri] for the site [subdomain]: `https://<sub>.bondxtech.com/_editor`
  /// and everything under `/_editor/`. [mainFrame] false (the editor's preview frames) also allows `about:blank`,
  /// `blob:` and `data:`. Everything else opens in the system browser.
  static bool allows(Uri uri, String subdomain, {bool mainFrame = true}) {
    // Frames inside the editor: the page canvas, the sandboxed custom-code origin, video and map embeds.
    // They cannot leave their frame, so any https frame is allowed; only the main frame is locked.
    if (!mainFrame && <String>{'about', 'blob', 'data', 'https'}.contains(uri.scheme)) {
      return true;
    }
    if (uri.scheme != 'https' || uri.host != SitesConfig.host(subdomain)) {
      return false;
    }
    if (uri.hasPort && uri.port != 443) {
      return false;
    }
    return uri.path == '/_editor' || uri.path.startsWith('/_editor/');
  }

  /// The JS function every answer goes to (`window.synapseEditorHost`), files included.
  static const String receiver = 'synapseEditorHost';

  /// What the app tells the editor it can do: `{type: "host", v: 1, caps: {pick, maxBytes, maxFiles}, platform}`.
  static Map<String, Object?> hostMessage({String? platform}) => <String, Object?>{
    'type': 'host',
    'v': version,
    'caps': WebFilePicker.caps,
    'platform': platform ?? WebFilePicker.platform,
  };

  /// The JavaScript that tells the editor what the app can do (sent right after "ready").
  static String host({String? platform}) => _call(hostMessage(platform: platform));

  /// The JavaScript that answers a publish: `window.synapseEditorHost({type: "published", number, url})`.
  static String published({required int number, required String url}) =>
      _call(<String, Object?>{'type': 'published', 'number': number, 'url': url});

  /// The JavaScript that answers a refused publish: `window.synapseEditorHost({type: "publish_failed", code})`.
  static String publishFailed(String code) =>
      _call(<String, Object?>{'type': 'publish_failed', 'code': code});

  /// The JavaScript that answers a rollback: `window.synapseEditorHost({type: "rolled_back", number, url})`.
  static String rolledBack({required int number, required String url}) =>
      _call(<String, Object?>{'type': 'rolled_back', 'number': number, 'url': url});

  /// The JavaScript that answers a refused rollback: `window.synapseEditorHost({type: "rollback_failed", code})`.
  static String rollbackFailed(String code) =>
      _call(<String, Object?>{'type': 'rollback_failed', 'code': code});

  static String _call(Map<String, Object?> msg) =>
      'if (typeof window.synapseEditorHost === "function") { window.synapseEditorHost(${jsonEncode(msg)}); }';
}
