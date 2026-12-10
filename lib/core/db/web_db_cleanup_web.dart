import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Deletes a browser database by name from both places the PowerSync web worker may keep it: the origin-private
/// file system (`drift_db/<name>`) and IndexedDB. Best effort: a missing database is not an error.
Future<void> deleteWebDatabase(String name) async {
  try {
    final web.FileSystemDirectoryHandle root = await web.window.navigator.storage
        .getDirectory()
        .toDart;
    final web.FileSystemDirectoryHandle drift = await root.getDirectoryHandle('drift_db').toDart;
    await drift.removeEntry(name, web.FileSystemRemoveOptions(recursive: true)).toDart;
  } on Object {
    // No such database (or no origin-private storage here).
  }
  try {
    web.window.indexedDB.deleteDatabase(name);
  } on Object {
    // Nothing to delete.
  }
}
