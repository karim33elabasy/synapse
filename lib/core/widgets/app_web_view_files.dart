import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart' as fs;
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' as ip;
import 'package:path/path.dart' as p;
import 'package:synapse/core/files/image_compress.dart';

/// Picking files for a page inside the app, with the device's own picker instead of the web view's.
///
/// Why: a web view's `<input type=file>` is a native path of each platform, and the macOS one killed the app
/// (flutter_inappwebview_macos opens an `NSOpenPanel` that a sandboxed app without the user-selected-files
/// entitlement can never show, so WebKit's completion handler is never called and WebKit raises
/// `NSInternalInconsistencyException`). So a page asks the app (`{v: 1, type: "pick", id, accept, multiple}`), the app
/// opens `file_selector` (Windows, macOS, Linux) or `image_picker` (Android, iOS, pictures), reads the bytes, applies
/// the caps below and sends the files back in base64 pieces through `evaluateJavascript` (the one channel that works
/// the same on WebView2, WKWebView and Android's WebView; no local server, no custom scheme that an https page could
/// not fetch). The receiving JS function is the caller's: the editor's `window.synapseEditorHost`, or the guard
/// script's `window.__synapseHostFiles` on any other page (`WebFileGuard`, app_web_view_guard.dart).
///
/// Messages to the page (one call each):
/// `{type: "picked", id, index, total, name, mime, size, seq, chunks, last, skipped, chunk}`,
/// `{type: "pick_cancelled", id}`, `{type: "pick_failed", id, code}` with code `too_large`, `not_allowed`, `busy`,
/// `unavailable` or `unreadable`.
class WebPickRequest {
  const WebPickRequest({required this.id, required this.accept, required this.multiple});

  /// Chosen by the page, echoed in every answer.
  final String id;

  /// The page's `accept` tokens, lower-case: MIME types (`image/png`), wildcards (`image/*`) or extensions (`.pdf`).
  /// Empty: any file.
  final List<String> accept;
  final bool multiple;

  static final RegExp _id = RegExp(r'^[A-Za-z0-9_-]{1,64}$');

  /// The request in a handler's first argument, or null when it is not a well-formed pick request.
  static WebPickRequest? parse(Object? m) {
    if (m is! Map || m['v'] != 1 || m['type'] != 'pick') {
      return null;
    }
    final Object? id = m['id'];
    if (id is! String || !_id.hasMatch(id)) {
      return null;
    }
    final Object? raw = m['accept'];
    final List<String> accept = <String>[
      if (raw is List)
        for (final Object? a in raw.take(30))
          if (a is String && a.trim().isNotEmpty && a.trim().length <= 100) a.trim().toLowerCase(),
    ];
    return WebPickRequest(id: id, accept: accept, multiple: m['multiple'] == true);
  }
}

/// One file read for the page.
class WebPickedFile {
  const WebPickedFile({required this.name, required this.mime, required this.bytes});

  final String name;
  final String mime;
  final Uint8List bytes;
}

/// What a pick came to.
sealed class WebPickOutcome {
  const WebPickOutcome();
}

/// Files read ([skipped]: chosen but left out for size, type or count).
class WebPickDone extends WebPickOutcome {
  const WebPickDone(this.files, {this.skipped = 0});

  final List<WebPickedFile> files;
  final int skipped;
}

/// The member closed the picker.
class WebPickCancelled extends WebPickOutcome {
  const WebPickCancelled();
}

/// Nothing usable: [code] says why.
class WebPickFailed extends WebPickOutcome {
  const WebPickFailed(this.code);

  final String code;
}

/// Opens the device's picker for [request]; null or empty when the member cancelled.
typedef NativeFilePicker = Future<List<fs.XFile>?> Function(WebPickRequest request);

/// The picker and its rules, without a web view (unit-tested).
abstract final class WebFilePicker {
  /// Largest single file handed to a page (the editor resizes pictures before uploading them).
  static const int maxFileBytes = 25 * 1024 * 1024;

  /// Most files in one pick.
  static const int maxFiles = 12;

  /// Most bytes in one pick, all files together (they are held in memory while sent).
  static const int maxTotalBytes = 100 * 1024 * 1024;

  /// Bytes per piece: 384 KiB → 512 KiB of base64 per `evaluateJavascript` (a multiple of 3: no padding inside).
  static const int chunkBytes = 384 * 1024;

  /// What the app announces to the editor: `{pick, maxBytes, maxFiles}`.
  static Map<String, Object?> get caps => <String, Object?>{
    'pick': true,
    'maxBytes': maxFileBytes,
    'maxFiles': maxFiles,
  };

  /// This system's name for the page (`windows`, `macos`, `linux`, `android`, `ios`).
  static String get platform => kIsWeb ? 'web' : Platform.operatingSystem;

  static const Map<String, String> _mimeByExt = <String, String>{
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'gif': 'image/gif',
    'heic': 'image/heic',
    'heif': 'image/heif',
    'bmp': 'image/bmp',
    'svg': 'image/svg+xml',
    'pdf': 'application/pdf',
    'txt': 'text/plain',
    'csv': 'text/csv',
    'mp4': 'video/mp4',
    'mov': 'video/quicktime',
    'mp3': 'audio/mpeg',
    'm4a': 'audio/mp4',
    'ogg': 'audio/ogg',
    'opus': 'audio/ogg',
    'wav': 'audio/wav',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'zip': 'application/zip',
  };

  /// The MIME type of a file by its name; [fallback] (the picker's own, if any) when the extension is unknown.
  static String mimeOf(String name, {String? fallback}) {
    final String ext = p.extension(name).replaceFirst('.', '').toLowerCase();
    return _mimeByExt[ext] ??
        (fallback != null && fallback.contains('/') ? fallback : 'application/octet-stream');
  }

  /// Whether [accept] (a request's tokens) lets a file of [name] / [mime] through. Empty: everything.
  static bool accepts(List<String> accept, String name, String mime) {
    if (accept.isEmpty) {
      return true;
    }
    final String ext = p.extension(name).toLowerCase();
    for (final String a in accept) {
      if (a.startsWith('.') ? a == ext : a == mime) {
        return true;
      }
      if (a.endsWith('/*') && mime.startsWith(a.substring(0, a.length - 1))) {
        return true;
      }
      if (a == '*/*' || a == '*') {
        return true;
      }
    }
    return false;
  }

  /// The extensions the native picker filters on for [accept]; null: no filter (any file, checked after the pick).
  @visibleForTesting
  static List<String>? extensionsFor(List<String> accept) {
    if (accept.isEmpty) {
      return null;
    }
    final Set<String> out = <String>{};
    for (final String a in accept) {
      if (a.startsWith('.')) {
        out.add(a.substring(1));
        continue;
      }
      final List<String> hit = <String>[
        for (final MapEntry<String, String> e in _mimeByExt.entries)
          if (a == e.value ||
              (a.endsWith('/*') && e.value.startsWith(a.substring(0, a.length - 1))))
            e.key,
      ];
      if (hit.isEmpty) {
        return null;
      }
      out.addAll(hit);
    }
    return out.toList()..sort();
  }

  static bool _onlyImages(List<String> accept) =>
      accept.isNotEmpty && accept.every((String a) => a.startsWith('image/'));

  /// The device's picker: pictures from the gallery on a phone, the system's open dialog everywhere else.
  static Future<List<fs.XFile>?> pickNative(WebPickRequest r) async {
    if (!kIsWeb && (Platform.isAndroid || Platform.isIOS) && _onlyImages(r.accept)) {
      final ip.ImagePicker picker = ip.ImagePicker();
      if (r.multiple) {
        return picker.pickMultiImage(requestFullMetadata: false);
      }
      final ip.XFile? one = await picker.pickImage(
        source: ip.ImageSource.gallery,
        requestFullMetadata: false,
      );
      return one == null ? null : <fs.XFile>[one];
    }
    final List<String>? ext = extensionsFor(r.accept);
    final List<fs.XTypeGroup> groups = ext == null
        ? const <fs.XTypeGroup>[]
        : <fs.XTypeGroup>[
            fs.XTypeGroup(
              label: _onlyImages(r.accept) ? 'images' : 'files',
              extensions: ext,
              mimeTypes: <String>[
                for (final String a in r.accept)
                  if (!a.startsWith('.')) a,
              ],
              // iOS filters only on uniform type identifiers: there every file passes and is checked after.
              uniformTypeIdentifiers: !kIsWeb && Platform.isIOS
                  ? const <String>['public.item']
                  : null,
            ),
          ];
    if (r.multiple) {
      return fs.openFiles(acceptedTypeGroups: groups);
    }
    final fs.XFile? one = await fs.openFile(acceptedTypeGroups: groups);
    return one == null ? null : <fs.XFile>[one];
  }

  /// The picture types that are made smaller before they are handed to a page.
  static const Set<String> compressible = <String>{'image/jpeg', 'image/png', 'image/webp'};

  /// Pictures up to this size are handed over as they are.
  static const int compressAbove = 400 * 1024;

  static Future<CompressResult> _compress(Uint8List bytes) =>
      ImageCompress.run(bytes, profile: CompressProfile.site);

  /// Opens the picker ([native] in tests) and reads what was chosen, within the caps. A big picture goes
  /// through [compress] first (the shared [ImageCompress]).
  static Future<WebPickOutcome> pick(
    WebPickRequest r, {
    NativeFilePicker? native,
    Future<CompressResult> Function(Uint8List bytes) compress = _compress,
  }) async {
    final List<fs.XFile>? chosen;
    try {
      chosen = await (native ?? pickNative)(r);
    } on Object {
      return const WebPickFailed('unavailable');
    }
    if (chosen == null || chosen.isEmpty) {
      return const WebPickCancelled();
    }
    final int most = r.multiple ? maxFiles : 1;
    final List<WebPickedFile> files = <WebPickedFile>[];
    int total = 0;
    int skipped = 0;
    int tooLarge = 0;
    int wrongType = 0;
    for (final fs.XFile f in chosen) {
      if (files.length >= most) {
        skipped++;
        continue;
      }
      final String name = _nameOf(f);
      final String mime = mimeOf(name, fallback: f.mimeType);
      if (!accepts(r.accept, name, mime)) {
        skipped++;
        wrongType++;
        continue;
      }
      try {
        final int size = await f.length();
        if (size > maxFileBytes || total + size > maxTotalBytes) {
          skipped++;
          tooLarge++;
          continue;
        }
        Uint8List bytes = await f.readAsBytes();
        if (bytes.length > maxFileBytes) {
          skipped++;
          tooLarge++;
          continue;
        }
        String outName = name;
        String outMime = mime;
        // A big photo is made smaller before it leaves the PC (the clinic's storage is small): never an
        // animation or a drawing, and the file as chosen is kept whenever making it smaller does not help.
        if (compressible.contains(mime) && bytes.length > compressAbove) {
          final CompressResult c = await compress(bytes);
          final Uint8List? small = c.bytes;
          if (small != null && small.length < bytes.length) {
            bytes = small;
            outMime = c.contentType;
            outName = '${p.basenameWithoutExtension(name)}.${c.extension}';
          }
        }
        total += bytes.length;
        files.add(WebPickedFile(name: outName, mime: outMime, bytes: bytes));
      } on Object {
        skipped++;
      }
    }
    if (files.isEmpty) {
      return WebPickFailed(
        tooLarge > 0
            ? 'too_large'
            : wrongType > 0
            ? 'not_allowed'
            : 'unreadable',
      );
    }
    return WebPickDone(files, skipped: skipped);
  }

  static String _nameOf(fs.XFile f) {
    final String n = f.name.isNotEmpty ? f.name : p.basename(f.path);
    final String clean = n.replaceAll(RegExp(r'[\u0000-\u001f\\/]'), '_');
    return clean.isEmpty
        ? 'file'
        : (clean.length > 200 ? clean.substring(clean.length - 200) : clean);
  }

  /// The messages that answer [id] with [outcome], in order (files cut into [chunkBytes] pieces, made one at a time).
  static Iterable<Map<String, Object?>> messages(String id, WebPickOutcome outcome) sync* {
    switch (outcome) {
      case WebPickCancelled():
        yield <String, Object?>{'type': 'pick_cancelled', 'id': id};
      case WebPickFailed(:final String code):
        yield <String, Object?>{'type': 'pick_failed', 'id': id, 'code': code};
      case WebPickDone(:final List<WebPickedFile> files, :final int skipped):
        for (int i = 0; i < files.length; i++) {
          final WebPickedFile f = files[i];
          final int chunks = math.max(1, (f.bytes.length / chunkBytes).ceil());
          for (int seq = 0; seq < chunks; seq++) {
            final int from = seq * chunkBytes;
            final int to = math.min(f.bytes.length, from + chunkBytes);
            yield <String, Object?>{
              'type': 'picked',
              'id': id,
              'index': i,
              'total': files.length,
              'name': f.name,
              'mime': f.mime,
              'size': f.bytes.length,
              'seq': seq,
              'chunks': chunks,
              'last': seq == chunks - 1,
              'skipped': skipped,
              'chunk': base64Encode(Uint8List.sublistView(f.bytes, from, to)),
            };
          }
        }
    }
  }

  /// `window.<fn>(msg)` when the page defines it (the page may have navigated away meanwhile).
  static String call(String fn, Map<String, Object?> msg) =>
      'if (typeof window.$fn === "function") { window.$fn(${jsonEncode(msg)}); }';

  /// Sends [outcome] for [id] to the page's [fn], one piece after the other (each waits for the web view).
  static Future<void> send({
    required Future<void> Function(String js) eval,
    required String fn,
    required String id,
    required WebPickOutcome outcome,
  }) async {
    for (final Map<String, Object?> m in messages(id, outcome)) {
      await eval(call(fn, m));
    }
  }

  static bool _busy = false;
  static DateTime? _lastCancel;

  /// Takes [request] for a page: opens the picker unless one is open (or was just cancelled: no picker loops), then
  /// answers through [eval] to [fn]. Returns at once with what the handler gives back to the page
  /// (`{accepted: true}` or `{accepted: false, code}`); the files follow. [onProblem] gets failure codes (a toast).
  static Map<String, Object?> take(
    WebPickRequest request, {
    required Future<void> Function(String js) eval,
    required String fn,
    NativeFilePicker? native,
    void Function(String code)? onProblem,
    @visibleForTesting DateTime Function()? now,
  }) {
    final DateTime at = (now ?? DateTime.now)();
    final DateTime? last = _lastCancel;
    if (_busy || (last != null && at.difference(last) < const Duration(seconds: 1))) {
      unawaited(
        send(
          eval: eval,
          fn: fn,
          id: request.id,
          outcome: const WebPickFailed('busy'),
        ).catchError((_) {}),
      );
      return <String, Object?>{'accepted': true};
    }
    _busy = true;
    unawaited(() async {
      try {
        final WebPickOutcome o = await pick(request, native: native);
        if (o is WebPickCancelled) {
          _lastCancel = (now ?? DateTime.now)();
        }
        if (o is WebPickFailed) {
          onProblem?.call(o.code);
        }
        if (o is WebPickDone && o.skipped > 0) {
          onProblem?.call('skipped');
        }
        await send(eval: eval, fn: fn, id: request.id, outcome: o);
      } on Object {
        // The web view went away while answering: nothing to tell.
      } finally {
        _busy = false;
      }
    }());
    return <String, Object?>{'accepted': true};
  }

  /// Tests: forget the lock and the last cancel.
  @visibleForTesting
  static void reset() {
    _busy = false;
    _lastCancel = null;
  }
}
