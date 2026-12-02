import 'dart:convert';

import 'package:synapse/features/sites/domain/entities/site_overview.dart';
import 'package:synapse/features/sites/domain/sites_config.dart';

/// What the website editor says to the app through `window.flutter_inappwebview.callHandler("synapseEditor", msg)`
/// (specs/024 contracts/worker-http.md › Bridge). Only these four messages exist; anything else is ignored.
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

/// Shows the editor at [url] (a one-time address of [subdomain]'s site) until it is closed; [publish] answers
/// the editor's "Publish".
typedef EditorOpener =
    Future<EditorOpened> Function(Uri url, String subdomain, EditorPublisher publish);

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
      'close' => EditorClose(saved: m['saved'] == true),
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

  /// The JavaScript that answers a publish: `window.synapseEditorHost({type: "published", number, url})`.
  static String published({required int number, required String url}) =>
      _call(<String, Object?>{'type': 'published', 'number': number, 'url': url});

  /// The JavaScript that answers a refused publish: `window.synapseEditorHost({type: "publish_failed", code})`.
  static String publishFailed(String code) =>
      _call(<String, Object?>{'type': 'publish_failed', 'code': code});

  static String _call(Map<String, Object?> msg) =>
      'if (typeof window.synapseEditorHost === "function") { window.synapseEditorHost(${jsonEncode(msg)}); }';
}
