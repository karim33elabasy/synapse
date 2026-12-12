import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

/// The web build of the file helper (specs/031 W-09): no file path exists in a browser, so a file made of bytes is
/// shown through a temporary Blob link, and saved as a download.
abstract class FileOpener {
  /// Opens [bytes] in a new browser tab (an image or a PDF shows there); false when the browser blocked it.
  static Future<bool> open(Uint8List bytes, {required String name, String? mime}) async {
    final String url = _blobUrl(bytes, name, mime);
    final web.Window? w = web.window.open(url, '_blank');
    // The link is released a little later: the new tab must have started to read it.
    Future<void>.delayed(const Duration(minutes: 1), () => web.URL.revokeObjectURL(url));
    return w != null;
  }

  /// Downloads [bytes] as the file [name].
  static Future<bool> save(Uint8List bytes, {required String name, String? mime}) async {
    final String url = _blobUrl(bytes, name, mime);
    final web.HTMLAnchorElement a = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..download = name;
    web.document.body?.append(a);
    a.click();
    a.remove();
    Future<void>.delayed(const Duration(seconds: 30), () => web.URL.revokeObjectURL(url));
    return true;
  }

  static String _blobUrl(Uint8List bytes, String name, String? mime) {
    final web.Blob blob = web.Blob(
      <JSAny>[bytes.toJS].toJS,
      web.BlobPropertyBag(type: mime ?? _mimeOf(name)),
    );
    return web.URL.createObjectURL(blob);
  }

  static String _mimeOf(String name) {
    final String n = name.toLowerCase();
    if (n.endsWith('.pdf')) {
      return 'application/pdf';
    }
    if (n.endsWith('.png')) {
      return 'image/png';
    }
    if (n.endsWith('.webp')) {
      return 'image/webp';
    }
    if (n.endsWith('.jpg') || n.endsWith('.jpeg')) {
      return 'image/jpeg';
    }
    return 'application/octet-stream';
  }
}
