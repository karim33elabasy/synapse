import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' as fs;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';

/// The one place a file that exists only as bytes is shown to the person or saved for them (specs/031 W-09). This is the
/// device build: a temporary file opened by the system's own app, or a file the person chooses the place of. The web
/// build has the same two calls without any file path (`file_opener_web.dart`).
abstract class FileOpener {
  static const Uuid _uuid = Uuid();

  /// A folder for temporary copies; tests replace it.
  static Future<Directory> Function() tempDir = getTemporaryDirectory;

  /// Opens [launch]; tests replace it.
  static Future<bool> Function(Uri uri) launch = (Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  /// Writes [bytes] to a temporary copy named [name] and opens it with the system's app; false when none could.
  static Future<bool> open(Uint8List bytes, {required String name, String? mime}) async {
    final Directory d = Directory('${(await tempDir()).path}${Platform.pathSeparator}synapse_open');
    if (!d.existsSync()) {
      await d.create(recursive: true);
    }
    final String ext = _extensionOf(name);
    final File f = File(
      '${d.path}${Platform.pathSeparator}${_uuid.v4()}${ext.isEmpty ? '' : '.$ext'}',
    );
    await f.writeAsBytes(bytes, flush: true);
    return launch(Uri.file(f.path));
  }

  /// Saves [bytes] where the person chooses (a desktop "Save as"); on a phone or tablet, where there is no such
  /// dialog, it opens the file so the person can share or save it from there. False when cancelled or not possible.
  static Future<bool> save(Uint8List bytes, {required String name, String? mime}) async {
    final bool desktop = Platform.isWindows || Platform.isMacOS || Platform.isLinux;
    if (!desktop) {
      return open(bytes, name: name, mime: mime);
    }
    final fs.FileSaveLocation? where = await fs.getSaveLocation(suggestedName: name);
    if (where == null) {
      return false;
    }
    await fs.XFile.fromData(bytes, name: name, mimeType: mime).saveTo(where.path);
    return true;
  }

  static String _extensionOf(String name) {
    final int dot = name.lastIndexOf('.');
    return dot < 0 || dot == name.length - 1 ? '' : name.substring(dot + 1).toLowerCase();
  }
}
