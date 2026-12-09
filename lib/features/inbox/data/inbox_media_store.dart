import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:synapse/core/files/file_opener.dart';
import 'package:synapse/features/inbox/domain/entities/inbox_extras.dart';
import 'package:uuid/uuid.dart';

/// Temporary copies of media opened in the system's app (a voice note, a video, a file). Nothing is
/// kept: [discardAll] deletes the folder when the Inbox closes, and the next start clears leftovers.
class InboxMediaStore {
  InboxMediaStore({required this.tempDir, required this.launch});

  /// The system's temporary folder (`path_provider`), injected so tests need no platform channel.
  final Future<Directory> Function() tempDir;

  /// `url_launcher`'s `launchUrl` for a file.
  final Future<bool> Function(Uri uri) launch;

  static const String _folder = 'synapse_media';
  static const Uuid _uuid = Uuid();

  Future<Directory> _dir() async {
    final Directory d = Directory('${(await tempDir()).path}${Platform.pathSeparator}$_folder');
    if (!d.existsSync()) {
      await d.create(recursive: true);
    }
    return d;
  }

  /// Writes [file] to a temporary copy and opens it; false when no app could open it.
  Future<bool> open(MediaFile file) async {
    // The web build has no folder: the shared helper opens the bytes through a browser link (specs/031 W-09).
    if (kIsWeb) {
      return FileOpener.open(file.bytes, name: 'file.${extensionOf(file.mime)}', mime: file.mime);
    }
    final Directory d = await _dir();
    final File f = File(
      '${d.path}${Platform.pathSeparator}${_uuid.v4()}.${extensionOf(file.mime)}',
    );
    await f.writeAsBytes(file.bytes, flush: true);
    return launch(Uri.file(f.path));
  }

  Future<void> discardAll() async {
    if (kIsWeb) {
      return;
    }
    final Directory d = Directory('${(await tempDir()).path}${Platform.pathSeparator}$_folder');
    if (d.existsSync()) {
      try {
        await d.delete(recursive: true);
      } on FileSystemException {
        // A file still open in its app is removed on the next start.
      }
    }
  }

  /// A file extension the system knows for [mime].
  static String extensionOf(String mime) {
    const Map<String, String> known = <String, String>{
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
      'audio/ogg': 'ogg',
      'audio/mpeg': 'mp3',
      'audio/mp4': 'm4a',
      'audio/aac': 'aac',
      'audio/amr': 'amr',
      'video/mp4': 'mp4',
      'video/3gpp': '3gp',
      'application/pdf': 'pdf',
      'application/msword': 'doc',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'docx',
      'application/vnd.ms-excel': 'xls',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'xlsx',
      'text/plain': 'txt',
    };
    final String base = mime.split(';').first.trim().toLowerCase();
    return known[base] ?? 'bin';
  }
}
